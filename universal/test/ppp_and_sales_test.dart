import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/apple_xray_binding.dart';
import 'package:vpn/core/engine/ppp_adapter.dart';
import 'package:vpn/core/engine/vpn_core_adapter.dart';
import 'package:vpn/core/engine/xray_mobile_binding.dart';
import 'package:vpn/core/import/profile_detector.dart';
import 'package:vpn/core/store/store_controller.dart';
import 'package:vpn/core/store/telegram_sales.dart';
import 'package:vpn/ui/page_frame.dart';
import 'package:vpn/ui/shell.dart';
import 'controller_lifecycle_test.dart' show MemoryRepository;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final detector = ProfileDetector();
  const channel = MethodChannel('test-pv-ppp');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  for (final apple in [true, false]) {
    for (final mode in ['sstp', 'l2tp-ipsec', 'l2tp']) {
      test(
        'PPP platform start, negotiated state and stop for $mode apple=$apple',
        () async {
          var running = false;
          var stops = 0;
          var starts = 0;
          final ipsec = mode != 'sstp';
          messenger.setMockMethodCallHandler(channel, (call) async {
            switch (call.method) {
              case 'stage':
                return running ? 'connected' : 'disconnected';
              case 'isRunning':
                return running;
              case 'prepare':
              case 'available':
                return true;
              case 'version':
                return 'test';
              case 'start':
              case 'connect':
                final request = jsonDecode(call.arguments['config'] as String);
                expect(request['pvPpp'], ipsec ? 'l2tp-ipsec' : 'sstp');
                expect(request['server'], 'unit.invalid');
                expect(request['password'], 'private-test');
                expect(request['psk'], ipsec ? 'test-key' : null);
                starts++;
                running = true;
                return apple ? true : null;
              case 'disconnect':
              case 'stop':
                stops++;
                running = false;
                return null;
              default:
                throw MissingPluginException();
            }
          });
          final adapter = PppAdapter(
            MemoryRepository(),
            (askKey) async {
              expect(askKey, ipsec);
              return (
                username: 'test-user',
                password: 'private-test',
                keyPassword: askKey ? 'test-key' : '',
              );
            },
            host: apple
                ? AppleXrayBinding(channel: channel, ppp: true)
                : const MethodChannelXrayBinding(channel: channel),
          );
          final registry = EngineRegistry()..register(adapter);
          final p = detector.detect('$mode://unit.invalid').toProfile();
          expect(registry.forProfile(p), same(adapter));
          expect((await adapter.probeCapabilities()).protocols, {
            'sstp',
            'l2tp-ipsec',
          });
          for (var i = 0; i < 3; i++) {
            await adapter.start(p);
            expect(await adapter.getState(), VpnConnectionState.connected);
            await adapter.stop();
            expect(await adapter.getState(), VpnConnectionState.disconnected);
          }
          expect(starts, 3);
          expect(stops, 3);
          expect(p.toJson().toString(), isNot(contains('private-test')));
          expect(
            (await adapter.collectDiagnostics()).toString(),
            isNot(contains('test-key')),
          );
        },
      );
    }
  }

  test(
    'PPP does not accept a missing PSK, unknown carrier, or embedded credentials',
    () async {
      final p = detector.detect('l2tp://unit.invalid').toProfile();
      final engine = PppAdapter(
        MemoryRepository(),
        (ipsec) async => (username: 'test', password: 'temp', keyPassword: ''),
        host: const MethodChannelXrayBinding(channel: channel),
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'isRunning');
        return false;
      });
      await expectLater(engine.start(p), throwsStateError);
      expect(engine.ownsSession, false);
      for (final link in [
        'ppp://unit.invalid',
        'sstp://u:p@unit.invalid',
        'l2tp://unit.invalid?psk=x',
        'l2tp-ipsec://user@unit.invalid',
      ]) {
        expect(() => detector.detect(link), throwsFormatException);
      }
      expect(
        await engine.validateProfile(p.copyWith(endpoint: 'test..invalid')),
        isNotEmpty,
      );
    },
  );

  test(
    'External sale links default off, blocked on iOS, no redirect or injected destination',
    () {
      for (final system in ['android', 'windows', 'macos', 'ios']) {
        expect(
          TelegramSales.configured(
            handle: 'ExampleStore',
            system: system,
            direct: false,
          ),
          isNull,
        );
      }
      expect(
        TelegramSales.configured(
          handle: 'ExampleStore',
          system: 'ios',
          direct: true,
        ),
        isNull,
      );
      for (final bad in [
        '',
        'https://other.invalid',
        'bot?start=token',
        'user/123',
        'share',
        'login',
        'proxy',
        '@ab',
        'x over',
        '@mail.example',
      ]) {
        expect(
          TelegramSales.configured(
            handle: bad,
            direct: true,
            system: 'android',
          ),
          isNull,
        );
      }
    },
  );

  for (final fa in [false, true]) {
    testWidgets('Direct distribution Telegram handoff and recovery RTL=$fa', (
      tester,
    ) async {
      final client = PVController(MemoryRepository());
      Uri? opened;
      final shop = StoreController(
        client,
        sales: TelegramSales.configured(
          system: 'android',
          direct: true,
          handle: '@ExampleStore',
          launch: (uri) async {
            opened = uri;
            return false;
          },
        ),
      );
      addTearDown(shop.dispose);
      addTearDown(client.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: pvTheme(Brightness.light),
          home: Directionality(
            textDirection: fa ? TextDirection.rtl : TextDirection.ltr,
            child: AppShell(controller: client, store: shop),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('nav-2')));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('telegram-sales'));
      await tester.ensureVisible(button);
      expect(opened, isNull);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(opened.toString(), 'https://t.me/ExampleStore');
      expect(find.byType(SelectableText), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Address form rejects pasted credentials and adds a bare server',
    (tester) async {
      final c = PVController(MemoryRepository());
      final shop = StoreController(c);
      addTearDown(shop.dispose);
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(controller: c, store: shop),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('main-action')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('More options'));
      await tester.tap(find.text('More options'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Server address'));
      await tester.tap(find.text('Server address'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'user:password@test.invalid',
      );
      await tester.pump();
      await tester.tap(find.text('Add server'));
      await tester.pumpAndSettle();
      expect(c.profiles, isEmpty);
      await tester.enterText(find.byType(TextField), 'test.invalid');
      await tester.pump();
      await tester.tap(find.text('Add server'));
      await tester.pumpAndSettle();
      expect(c.profiles.single.endpoint, 'test.invalid');
      expect(c.profiles.single.protocol, 'SSTP');
    },
  );
}
