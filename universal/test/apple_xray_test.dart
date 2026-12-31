import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/core/engine/apple_xray_binding.dart';
import 'package:vpn/core/engine/xray_adapter.dart';
import 'package:vpn/core/engine/xray_config_builder.dart';
import 'package:vpn/core/import/profile_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('pvnetwork.test.apple');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const builder = XrayConfigBuilder();
  final profile = ProfileDetector()
      .detect('trojan://demo@server.example:443')
      .toProfile();
  final config = jsonEncode(builder.buildMap(profile, apple: true));
  late AppleXrayBinding binding;
  late String stage;
  late List<String> calls;
  late bool accept;
  late bool complete;
  setUp(() {
    stage = 'disconnected';
    calls = [];
    accept = true;
    complete = true;
    binding = AppleXrayBinding(
      channel: channel,
      poll: const Duration(milliseconds: 1),
      deadline: const Duration(milliseconds: 70),
    );
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'available':
          return true;
        case 'stage':
          return stage;
        case 'connect':
          final args = call.arguments as Map;
          expect(args['engine'], 'xray');
          expect(args['config'], config);
          if (accept) stage = complete ? 'connected' : 'connecting';
          return accept;
        case 'disconnect':
          stage = 'disconnected';
          return null;
        case 'status':
          return '{"byte_in":24,"byte_out":13}';
        case 'reset':
          return '';
        case 'probe':
          return '73';
        default:
          throw MissingPluginException();
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('Apple packet flow accepts encrypted routed configs only', () async {
    final adapter = XrayAdapter(binding: binding);
    expect(await adapter.generateConfig(profile), config);
    expect(await binding.validateConfig(config), isTrue);
    expect(await binding.validateConfig(builder.build(profile)), isFalse);
    expect(await binding.validateConfig('{}'), isFalse);
    expect(
      await binding.validateConfig(config.replaceFirst('"tun"', '"http"')),
      isFalse,
    );
    expect(
      (await adapter.probeCapabilities()).protocols,
      containsAll(['wireguard', 'vmess', 'vless', 'hysteria2']),
    );
    expect(
      (await adapter.probeCapabilities()).protocols,
      isNot(contains('socks')),
    );
    for (final raw in [
      'trojan://demo@server.example:443?allowInsecure=true',
      'socks5://host.example:1080',
    ]) {
      expect(
        await adapter.validateProfile(
          ProfileDetector().detect(raw).toProfile(),
        ),
        isNotEmpty,
      );
    }
    await adapter.dispose();
  });

  test(
    'Apple startup confirmation, counters, probe restrictions and stop repeat',
    () async {
      for (var i = 0; i < 3; i++) {
        await binding.start(config);
        expect(await binding.isRunning(), isTrue);
        expect(await binding.queryDownlink(), 24);
        expect(await binding.queryUplink(), 13);
        expect(await binding.measureDelay('https://other.invalid'), -1);
        expect(await binding.measureDelay(XrayAdapter.probeUrl), 73);
        await binding.stop();
        expect(await binding.isRunning(), isFalse);
      }
      expect(calls.where((e) => e == 'probe'), hasLength(3));
      expect(calls.where((e) => e == 'disconnect'), hasLength(3));
    },
  );

  test('A refused or foreign session must never be stopped', () async {
    final adapter = XrayAdapter(binding: binding);
    stage = 'connected';
    await expectLater(adapter.start(profile), throwsStateError);
    stage = 'disconnected';
    accept = false;
    await expectLater(adapter.start(profile), throwsStateError);
    expect(calls, isNot(contains('disconnect')));
    await adapter.dispose();
  });

  test('A stalled start is cleaned up and the next attempt succeeds', () async {
    complete = false;
    final adapter = XrayAdapter(binding: binding);
    await expectLater(adapter.start(profile), throwsStateError);
    expect(stage, 'disconnected');
    complete = true;
    await adapter.start(profile);
    expect(stage, 'connected');
    await adapter.stop();
    await adapter.dispose();
  });
}
