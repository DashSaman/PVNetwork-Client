import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/ikev2_adapter.dart';
import 'package:vpn/core/engine/vpn_core_adapter.dart';
import 'package:vpn/core/import/profile_detector.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/core/storage/secret_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final detector = ProfileDetector();
  final profile = detector.detect('ikev2://test.example').toProfile();
  const channel = MethodChannel('test-pv-ike');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Ikev2Adapter ike;
  late String stage;
  late bool allowed;
  late int stops, starts;
  setUp(() {
    stage = 'disconnected';
    allowed = true;
    stops = starts = 0;
    ike = Ikev2Adapter(ProfileRepository(secretStore: InMemorySecretStore()), (
      user,
      key,
    ) async {
      expect(user, isTrue);
      expect(key, isFalse);
      return (username: 'alice', password: 'test-password', keyPassword: '');
    }, channel: channel);
    messenger.setMockMethodCallHandler(channel, (message) async {
      switch (message.method) {
        case 'stage':
          return stage;
        case 'available':
          return true;
        case 'connect':
          starts++;
          expect(message.arguments, {
            'server': 'test.example',
            'username': 'alice',
            'password': 'test-password',
          });
          if (allowed) stage = 'connected';
          return allowed;
        case 'disconnect':
          stops++;
          stage = 'disconnected';
          return null;
        default:
          throw MissingPluginException();
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test(
    'Existing IKEv2 profiles use the system adapter when registered, no SSTP or L2TP fallback',
    () async {
      final registry = EngineRegistry()..register(ike);
      expect(registry.forProfile(profile), same(ike));
      for (final scheme in ['sstp', 'l2tp-ipsec']) {
        expect(
          registry.forProfile(
            detector.detect('$scheme://demo.example').toProfile(),
          ),
          isNull,
        );
      }
      expect(
        await ike.validateProfile(profile.copyWith(endpoint: 'test..example')),
        isNotEmpty,
      );
      expect((await ike.probeCapabilities()).protocols, {'ikev2'});
      expect(profile.toJson().toString(), isNot(contains('test-password')));
    },
  );
  test(
    'Three IKEv2 connect/stop cycles require native stage confirmation',
    () async {
      for (var i = 0; i < 3; i++) {
        await ike.start(profile);
        expect(await ike.getState(), VpnConnectionState.connected);
        await ike.stop();
        expect(await ike.getState(), VpnConnectionState.disconnected);
      }
      expect(starts, 3);
      expect(stops, 3);
    },
  );
  test(
    'Do not stop someone else’s VPN, clean up a rejected provisioning attempt',
    () async {
      stage = 'connected';
      await expectLater(ike.start(profile), throwsStateError);
      await ike.stop();
      expect(stops, 0);
      stage = 'disconnected';
      allowed = false;
      await expectLater(ike.start(profile), throwsStateError);
      await ike.stop();
      expect(stops, 1);
      expect(await ike.healthCheck(), isFalse);
    },
  );
}
