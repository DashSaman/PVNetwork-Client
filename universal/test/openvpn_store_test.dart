import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openvpn_flutter/openvpn_flutter.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/openvpn_adapter.dart';
import 'package:vpn/core/engine/windows_openvpn_adapter.dart';
import 'package:vpn/core/engine/windows_xray_binding.dart';
import 'package:vpn/core/engine/xray_config_builder.dart';
import 'package:vpn/core/import/profile_detector.dart';
import 'package:vpn/core/import/subscription.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/core/storage/secret_store.dart';
import 'package:vpn/core/store/catalog.dart';
import 'package:vpn/core/store/store_controller.dart';
import 'package:vpn/ui/privacy_gate.dart';
import 'package:vpn/ui/shell.dart';

const ovpn = '''
client
dev tun
proto udp
remote vpn.example.org 1194
remote-cert-tls server
auth-user-pass
<ca>
EXAMPLE
</ca>
''';

class FakePlugin extends OpenVPN {
  VPNStage now = VPNStage.disconnected;
  bool allowed = true, failed = false;
  int starts = 0, stops = 0;
  @override
  bool get initialized => true;
  @override
  Future<bool> requestPermissionAndroid() async => allowed;
  @override
  Future<VPNStage> stage() async => now;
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
    starts++;
    expect(config, contains('remote vpn.example.org 1194'));
    expect(username, 'demo');
    expect(password, 'sample');
    now = failed ? VPNStage.auth_failed : VPNStage.connected;
    return true;
  }

  @override
  Future<void> disconnect() async {
    stops++;
    now = VPNStage.disconnected;
  }
}

void main() {
  testWidgets('small Persian screens expose working home and engine settings', (tester) async {
    tester.view.physicalSize = const Size(360,780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = PVController(ProfileRepository());
    final shop = StoreController(c);
    await tester.pumpWidget(MaterialApp(home:Directionality(textDirection:TextDirection.rtl,
      child: AppShell(controller:c,store:shop))));
    await tester.pumpAndSettle();
    expect(find.text('افزودن سرور'),findsOneWidget);
    await tester.tap(find.text('سرورها')); await tester.pumpAndSettle();
    expect(find.text('هنوز سروری ندارید'),findsOneWidget);
    await tester.tap(find.text('اشتراک')); await tester.pumpAndSettle();
    expect(find.textContaining('خرید اشتراک جدید فعلاً فعال نیست'), findsOneWidget);
    await tester.tap(find.text('تنظیمات')); await tester.pumpAndSettle();
    expect(find.text('بررسی موتورهای اتصال'),findsOneWidget);
    expect(tester.takeException(),isNull);
    c.dispose();shop.dispose();
  });
  test('Windows OpenVPN credentials cannot close the inline block or inject a directive', () {
    final parsed = OpenVpnProfile.parse(ovpn);
    String prepare(String pass) =>
        WindowsOpenVpnAdapter.prepareConfig(parsed, (username: 'demo', password: pass, keyPassword: ''));
    expect(prepare('sample'), contains('<auth-user-pass>\ndemo\nsample\n</auth-user-pass>'));
    for (final bad in ['', 'line\nup program', '</auth-user-pass>', 'abc\rdef', 'a\x00b']) {
      expect(() => prepare(bad), throwsFormatException);
    }
    expect(
      () => WindowsOpenVpnAdapter.prepareConfig(OpenVpnProfile(ovpn, true, true), null),
      throwsFormatException,
    );
  });
  test('OpenVPN allows inline TLS profiles and rejects scripts, local files and hidden directives', () {
    expect(OpenVpnProfile.parse(ovpn).userPass, isTrue);
    expect(OpenVpnProfile.parse(ovpn.replaceFirst('udp', 'tcp-client')).config, contains('tcp-client'));
    for (final extra in [
      'up script',
      'config extra',
      'auth-user-pass file',
      'management localhost 99',
      'plugin evil',
      '--up bad',
      'cipher none',
      'log file',
      '<ca>\nmalformed',
      '<auth-user-pass>\npassword\n</auth-user-pass>',
    ]) {
      expect(() => OpenVpnProfile.parse('$ovpn\n$extra'), throwsFormatException);
    }
    expect(
      () => OpenVpnProfile.parse(ovpn.replaceFirst('remote-cert-tls server', '')),
      throwsFormatException,
    );
    expect(
      () => OpenVpnProfile.parse(ovpn.replaceFirst('<ca>', '<ca>\n </ca>\nup file')),
      throwsFormatException,
    );
  });

  for (final result in ['ok', 'denied', 'auth_error']) {
    test('OpenVPN plugin lifecycle $result with protected imported credentials', () async {
      final fake = FakePlugin()
        ..allowed = result != 'denied'
        ..failed = result == 'auth_error';
      final secrets = InMemorySecretStore();
      final repo = ProfileRepository(secretStore: secrets);
      final profile = await repo.secureImportedProfile(ProfileDetector().detect(ovpn).toProfile());
      final c = PVController(repo);
      c.registry.register(
        OpenVpnAdapter(
          repo,
          (_, _) async => (username: 'demo', password: 'sample', keyPassword: ''),
          plugin: fake,
          android: true,
        ),
      );
      c.profiles.add(profile);
      c.selectedId = profile.id;
      expect(profile.rawSource, isNot(contains('EXAMPLE')));
      await c.connect();
      expect(c.linkState, result == 'ok' ? PVLinkState.connected : PVLinkState.error);
      expect(fake.starts, result == 'denied' ? 0 : 1);
      expect(c.lastError ?? '', isNot(contains('sample')));
      if (result == 'ok') {
        await c.disconnect();
        expect(c.linkState, PVLinkState.disconnected);
      }
      expect(fake.stops, result == 'denied' ? 0 : 1);
      expect(c.activeAdapter, isNull);
      c.dispose();
      fake.dispose();
    });
  }

  test('Windows TUN uses explicit DNS, IPv4/IPv6 routes, auto binding and no log', () {
    final base = const XrayConfigBuilder().build(
      ProfileDetector().detect('trojan://fake@server.example:443').toProfile(),
    );
    final config = jsonDecode(WindowsXrayBinding.windowsConfig(base));
    final settings = config['inbounds'].single['settings'];
    expect(settings['autoSystemRoutingTable'], hasLength(4));
    expect(settings['autoOutboundsInterface'], 'auto');
    expect(settings['dns'], isNotEmpty);
    expect(config['log']['loglevel'], 'none');
  });

  test('catalog and entitlement require approved identifiers, active verification and exact product', () {
    final catalog = Catalog.parse({
      'version': 1,
      'markets': {
        'US': {
          'play': ['p1'],
        },
        'USA': {
          'apple': ['a1'],
        },
      },
    });
    expect(catalog.products('us', 'play'), {'p1'});
    expect(catalog.products('USA', 'apple'), {'a1'});
    expect(catalog.products('ZZ', 'play'), isEmpty);
    expect(catalog.products('ZZ', 'apple'), isEmpty);
    expect(catalog.products('ZZ', 'windows'), isEmpty);
    expect(
      () => Catalog.parse({
        'version': 1,
        'markets': {
          'US': {
            'play': ['https://other.invalid'],
          },
        },
      }),
      throwsFormatException,
    );
    for (final bad in [
      'http://example.org',
      'https://user:pass@example.org',
      'https://example.org/path',
      '',
    ]) {
      expect(StoreGateway.configured(bad), isNull);
    }
    final verified = {'active': true, 'verified': true, 'profile': ovpn, 'productId': 'p1'};
    expect(StoreGateway.verifiedProfile(verified, 'p1'), ovpn);
    for (final bad in [
      {'active': false},
      {'verified': false},
      {'profile': ''},
      {'productId': 'p2'},
    ]) {
      expect(() => StoreGateway.verifiedProfile({...verified, ...bad}, 'p1'), throwsStateError);
    }
  });

  test('unsafe subscription links rejected before making a request', () async {
    for (final url in [
      'http://example.org/sub',
      'https://user:pass@example.org/sub',
      'https://example.org/sub#token',
    ]) {
      await expectLater(fetchSubscription(Uri.parse(url)), throwsStateError);
    }
  });

  testWidgets(
    'decline prevents access, review and consent unlock personal profiles without a store account',
    (tester) async {
      int accepted = 0;
      final c = PVController(ProfileRepository());
      final shop = StoreController(c);
      await tester.pumpWidget(
        MaterialApp(
          home: PrivacyGate(
            accept: () async {
              accepted++;
            },
            child: AppShell(controller: c, store: shop),
          ),
        ),
      );
      await tester.ensureVisible(find.textContaining('Decline'));
      await tester.tap(find.textContaining('Decline'));
      await tester.pumpAndSettle();
      expect(accepted, 0);
      expect(find.text('Connect'), findsNothing);
      await tester.tap(find.textContaining('Review privacy'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('Agree and continue'));
      await tester.tap(find.textContaining('Agree and continue'));
      await tester.pumpAndSettle();
      expect(accepted, 1);
      expect(find.text('Add a server'), findsOneWidget);
      await tester.tap(find.text('Plans'));
      await tester.pumpAndSettle();
      expect(find.textContaining('New plans are currently unavailable'), findsOneWidget);
      expect(find.text('Sign in to buy'), findsNothing);
      expect(tester.takeException(), isNull);
      c.dispose();
      shop.dispose();
    },
  );
}
