import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openvpn_flutter/openvpn_flutter.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/openvpn_adapter.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/ui/settings_page.dart';
import 'openvpn_store_test.dart' show ovpn, FakePlugin;

class _Android extends FakePlugin {
  String? lastFailure;
  bool earlyExit = false;

  @override
  Future<String?> lastError() async => lastFailure;

  @override
  Future<VPNStage> stage() async {
    if (earlyExit && now == VPNStage.connected) return VPNStage.error;
    return now;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'The installed version shown in settings matches the build manifest',
    () {
      final match = RegExp(r'^version: (\S+)\+(\d+)$', multiLine: true)
          .firstMatch(
            File('pubspec.yaml').readAsStringSync().replaceAll('\r', ''),
          )!;
      expect(appBuild, '${match[1]} (${match[2]})');
    },
  );

  test(
    'Importing an OpenVPN file while idle selects it and keeps the original login on repeat',
    () async {
      final c = PVController(ProfileRepository());
      addTearDown(c.dispose);
      await c.addRaw('vless://old@one.example:443?security=tls');
      await c.addRaw(ovpn, source: 'file:ovpn');
      final id = c.profiles.first.id;
      expect(c.selectedId, id);
      await c.repository.saveOpenVpnLogin(id, 'existing test entry');
      await c.addRaw(ovpn.replaceAll('\n', '\r\n'), source: 'file:ovpn');
      expect(c.profiles.length, 2);
      expect(c.selectedId, id);
      expect(await c.repository.readOpenVpnLogin(id), 'existing test entry');
      await c.addRaw(ovpn.replaceFirst('1194', '1195'), source: 'file:ovpn');
      expect(c.profiles.length, 3);
      expect(c.selectedId, isNot(id));
      expect(await c.repository.readOpenVpnLogin(c.selectedId!), isNull);
      final restored = PVController(ProfileRepository());
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.selectedId, c.selectedId);
    },
  );

  for (final scenario in ['permission', 'transport', 'rejected']) {
    test(
      'Saved login after a cold repository reload and a $scenario failure',
      () async {
        var prompts = 0;
        final native = _Android();
        addTearDown(native.dispose);
        OpenVpnAdapter make(ProfileRepository repo) => OpenVpnAdapter(
          repo,
          (_, _) async => fail('unexpected fallback'),
          android: true,
          plugin: native,
          loginPrompt: () async {
            prompts++;
            return (
              credentials: (
                username: 'demo',
                password: 'sample',
                keyPassword: '',
              ),
              remember: true,
            );
          },
        );
        final c = PVController(ProfileRepository());
        addTearDown(c.dispose);
        await c.addRaw(ovpn, source: 'file:ovpn');
        final initial = make(c.repository);
        await initial.start(c.selected!);
        await initial.stop();
        final restored = ProfileRepository();
        final p = (await restored.loadProfiles()).single;
        final adapter = make(restored);
        native.allowed = scenario != 'permission';
        native.earlyExit = scenario != 'permission';
        native.lastFailure = scenario == 'rejected'
            ? 'AUTH_FAILED,synthetic private text'
            : 'Network is unreachable';
        await expectLater(
          adapter.start(p),
          scenario == 'permission'
              ? throwsA(isA<PlatformException>())
              : throwsStateError,
        );
        await adapter.stop();
        expect(prompts, 1);
        expect(adapter.issue, switch (scenario) {
          'permission' => OpenVpnIssue.permission,
          'transport' => OpenVpnIssue.network,
          _ => OpenVpnIssue.login,
        });
        expect(
          await restored.readOpenVpnLogin(p.id),
          scenario == 'rejected' ? isNull : isNotNull,
        );
        native.allowed = true;
        native.earlyExit = false;
        native.lastFailure = null;
        await adapter.start(p);
        expect(prompts, scenario == 'rejected' ? 2 : 1);
        await adapter.stop();
      },
    );
  }
}
