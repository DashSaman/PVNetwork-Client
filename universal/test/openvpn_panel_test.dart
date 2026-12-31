import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openvpn_flutter/openvpn_flutter.dart';
import 'package:vpn/core/engine/openvpn_adapter.dart';
import 'package:vpn/core/engine/quality.dart';
import 'package:vpn/core/import/profile_detector.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/core/storage/secret_store.dart';
import 'package:vpn/ui/credentials.dart';
import 'openvpn_store_test.dart' show ovpn, FakePlugin;

const auto = '''
remote vpn.example.org 1194
proto udp
client
dev tun
remote-cert-tls server
auth SHA512
ignore-unknown-option block-outside-dns
<cert>
TEST
</cert>
<key>
TEST
</key>
<ca>
TEST
</ca>
<tls-crypt>
TEST
</tls-crypt>
''';

class _CertificatePlugin extends FakePlugin {
  @override
  Future<bool> connect(
    String config,
    String name, {
    String? username,
    String? password,
    List<String>? bypassPackages,
    List<String>? allowedPackages,
    bool? certIsRequired,
    String? privateKeyPassword,
    DateTime? expireAt,
  }) async {
    expect([username, password, privateKeyPassword], everyElement(isNull));
    expect(config, contains('<tls-crypt>'));
    expect(config, isNot(contains('ignore-unknown-option')));
    expect(config, isNot(contains('auth-user-pass')));
    starts++;
    now = VPNStage.connected;
    return true;
  }
}

class _Client implements HttpClient {
  int opened = 0;
  @override
  Future<HttpClientRequest> getUrl(Uri uri) async {
    opened++;
    await Future<void>.delayed(const Duration(milliseconds: 260));
    return _Request();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Request implements HttpClientRequest {
  @override
  Future<HttpClientResponse> close() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return _Response();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  @override
  int get statusCode => 204;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => const Stream<List<int>>.empty().listen(onData, onDone: onDone);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  test('Panel profile connects with a certificate and no prompt', () async {
    final repo = ProfileRepository(secretStore: InMemorySecretStore());
    final p = await repo.secureImportedProfile(
      ProfileDetector().detect(auto).toProfile(),
    );
    final plugin = _CertificatePlugin();
    final adapter = OpenVpnAdapter(
      repo,
      (_, _) async => fail('unnecessary prompt'),
      plugin: plugin,
      android: true,
    );
    final issues = await adapter.validateProfile(p);
    expect(issues, isEmpty);
    await adapter.start(p);
    expect(plugin.starts, 1);
    await adapter.stop();
    plugin.dispose();
  });
  test('Compatibility waiver cannot enable unsupported options', () {
    for (final bad in [
      'script-security',
      'up',
      'config',
      'block-outside-dns up',
      'block-outside-dns\nup script',
    ]) {
      expect(
        () => OpenVpnProfile.parse(auto.replaceFirst('block-outside-dns', bad)),
        throwsFormatException,
      );
    }
    expect(
      OpenVpnProfile.parse('$auto\nblock-outside-dns\n').config,
      contains('\nblock-outside-dns\n'),
    );
  });
  testWidgets('OpenVPN allows an explicit opt-in to save a login', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => promptOpenVpnLogin(context),
            child: const Text('Sign in'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Sign in'));
    await t.pumpAndSettle();
    expect(find.text('Save login on this device'), findsOneWidget);
    expect(t.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await t.tap(find.byType(Checkbox));
    await t.pumpAndSettle();
    expect(t.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
  });
  test('Device response timing excludes DNS and TLS setup', () async {
    final client = _Client();
    var created = 0;
    await HttpOverrides.runZoned(
      () async {
        final probe = DeviceHttpsProbe();
        try {
          for (var i = 0; i < 4; i++) {
            expect(await probe.sample(), inInclusiveRange(1, 200));
          }
        } finally {
          probe.close();
        }
      },
      createHttpClient: (_) {
        created++;
        return client;
      },
    );
    expect(created, 1);
    expect(client.opened, 4);
  });
  for (final remember in [false, true]) {
    test(
      'Secure login opt-in $remember across engine restarts and profile deletion',
      () async {
        final storage = InMemorySecretStore();
        final repo = ProfileRepository(secretStore: storage);
        final p = await repo.secureImportedProfile(
          ProfileDetector().detect(ovpn).toProfile(),
        );
        var prompts = 0;
        for (var i = 0; i < 2; i++) {
          final plugin = FakePlugin();
          final adapter = OpenVpnAdapter(
            repo,
            (_, _) async => fail('unexpected fallback'),
            loginPrompt: () async {
              prompts++;
              return (
                credentials: (
                  username: 'demo',
                  password: 'sample',
                  keyPassword: '',
                ),
                remember: remember,
              );
            },
            plugin: plugin,
            android: true,
          );
          await adapter.start(p);
          expect(plugin.starts, 1);
          await adapter.stop();
          plugin.dispose();
          expect(
            await repo.readOpenVpnLogin(p.id),
            remember ? isNotNull : isNull,
          );
          expect(p.toJson().toString(), isNot(contains('sample')));
          expect(
            (await repo.resolveSecrets(p)).rawSource,
            isNot(contains('sample')),
          );
        }
        expect(prompts, remember ? 1 : 2);
        await repo.deleteProfileSecrets(p);
        expect(storage.values, isEmpty);
      },
    );
  }
  test(
    'Rejected login never saved, no reuse after a server change, explicit forget',
    () async {
      final repo = ProfileRepository(secretStore: InMemorySecretStore());
      final p = ProfileDetector().detect(ovpn).toProfile();
      final plugin = FakePlugin()..failed = true;
      var prompts = 0;
      final adapter = OpenVpnAdapter(
        repo,
        (_, _) async => fail('unexpected fallback'),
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
        plugin: plugin,
        android: true,
      );
      await expectLater(adapter.start(p), throwsStateError);
      await adapter.stop();
      expect(await repo.readOpenVpnLogin(p.id), isNull);
      plugin.failed = false;
      await adapter.start(p);
      await adapter.stop();
      expect(prompts, 2);
      plugin.failed = true;
      await expectLater(adapter.start(p), throwsStateError);
      await adapter.stop();
      expect(prompts, 2);
      expect(await repo.readOpenVpnLogin(p.id), isNull);
      plugin.failed = false;
      await adapter.start(p);
      await adapter.stop();
      final changed = p.copyWith(
        rawSource: '${ovpn}remote backup.example.org 1195\n',
      );
      await adapter.start(changed);
      await adapter.stop();
      expect(prompts, 4);
      await repo.forgetOpenVpnLogin(p.id);
      await adapter.start(changed);
      await adapter.stop();
      expect(prompts, 5);
      plugin.dispose();
    },
  );
}
