import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/custom_routes.dart';
import 'package:vpn/core/engine/openvpn_adapter.dart';
import 'package:vpn/core/engine/quality.dart';
import 'package:vpn/core/engine/xray_adapter.dart';
import 'package:vpn/core/import/qr_image.dart';
import 'package:vpn/core/import/smart_import.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/ui/add_connection.dart';
import 'package:vpn/ui/route_editor.dart';
import 'package:zxing2/qrcode.dart' as qr;

import 'controller_test.dart' show FakeBinding, vlessProfile;
import 'multiprotocol_test.dart' show wgTestProfile;

const sample = 'trojan://synthetic@demo.invalid:443#Example';
const ovpn = '''# synthetic text
client
dev tun
proto tcp
remote test.invalid 1194
remote-cert-tls server
verify-x509-name test name
auth-user-pass
route 192.0.2.0 255.255.255.0
<ca>
synthetic fixture
</ca>
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  for (final name in [
    'example.ovpn',
    'file.bin',
    'document',
    'test.ovpn (1)',
  ]) {
    test('OpenVPN content survives provider name $name', () async {
      final document = XFile.fromData(
        utf8.encode('\ufeff$ovpn'),
        path: name,
        name: name,
      );
      final parsed = SmartImport.parse(await readConfiguration(document));
      expect(parsed.summary, 'OpenVPN TCP');
      expect(OpenVpnProfile.parse(parsed.text).userPass, isTrue);
      expect(
        () => OpenVpnProfile.parse('${parsed.text}\nup /tmp/program'),
        throwsFormatException,
      );
    });
  }
  test('Binary, oversized, unknown and mixed inputs are rejected', () async {
    await expectLater(
      readConfiguration(XFile.fromData(Uint8List(3))),
      throwsFormatException,
    );
    await expectLater(
      readConfiguration(XFile.fromData(Uint8List(maxConfigBytes + 1))),
      throwsFormatException,
    );
    for (final value in [
      'bad',
      'https://user:pass@demo.invalid/sub',
      'http://demo.invalid',
      'https://demo.invalid\n$sample',
    ]) {
      expect(() => SmartImport.parse(value), throwsFormatException);
    }
  });
  test(
    'Input detection for HTTPS, full WireGuard and proxy lists in plain text and Base64',
    () {
      for (final wrap in <String Function(String)>[
        (s) => s,
        (s) => base64Encode(utf8.encode(s)),
      ]) {
        const url = 'https://demo.invalid/subscribe?key=synthetic';
        expect(SmartImport.parse(wrap(url)).subscription, url);
        expect(SmartImport.parse(wrap(wgTestProfile())).summary, 'WireGuard');
        expect(SmartImport.parse(wrap(ovpn)).summary, 'OpenVPN TCP');
        expect(
          SmartImport.parse(
            wrap('$sample\nvless://synthetic@example.org:443?security=tls'),
          ).items,
          hasLength(2),
        );
      }
    },
  );
  test('QR modules round trip to the same import path without network', () {
    for (final value in [
      sample,
      wgTestProfile(),
      'https://example.org/sub',
      'vless://synthetic@example.org:443?security=tls',
    ]) {
      final m = qr.Encoder.encode(value, qr.ErrorCorrectionLevel.m).matrix!;
      final dim = (m.width + 8) * 5;
      final bytes = Uint8List(dim * dim * 4)..fillRange(0, dim * dim * 4, 255);
      for (var y = 0; y < m.height * 5; y++) {
        for (var x = 0; x < m.width * 5; x++) {
          if (m.get(x ~/ 5, y ~/ 5) == 1) {
            final i = ((y + 20) * dim + x + 20) * 4;
            bytes.fillRange(i, i + 3, 0);
          }
        }
      }
      final read = decodeQrPixels((width: dim, height: dim, bytes: bytes));
      expect(read, value);
      expect(SmartImport.parse(read).summary, SmartImport.parse(value).summary);
    }
  });
  testWidgets(
    'Clipboard is read only on tap and a subscription waits for consent',
    (t) async {
      var reads = 0;
      final bus =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      bus.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          reads++;
          return {'text': reads == 1 ? sample : 'https://demo.invalid/sub'};
        }
        return null;
      });
      addTearDown(
        () => bus.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final c = PVController(ProfileRepository());
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showAddConnection(ctx, c),
                child: const Text('import'),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 2; i++) {
        await t.tap(find.text('import'));
        await t.pumpAndSettle();
        expect(reads, i);
        expect(find.text('Import QR code'), findsOneWidget);
        await t.tap(find.text('Import from clipboard'));
        await t.pumpAndSettle();
        expect(c.profiles, hasLength(1));
        expect(c.selected!.protocol.toLowerCase(), 'trojan');
      }
      expect(find.text('Preview'), findsOneWidget);
      expect(reads, 2);
      c.dispose();
    },
  );
  test(
    'Route validation, secure reload, DNS priority, exclusions and WireGuard isolation',
    () async {
      UserRoute rule(String s, {bool direct = false}) =>
          UserRoute.parse(s, direct: direct);
      for (final s in [
        '1.2.3.999',
        '172.16.0.2/16',
        '0.0.0.0/0',
        'example.*',
        'evil/24',
        'domain:foo.com',
        'https://host.test',
        'localhost',
        'bad..example',
        '2001:db8::/129',
      ]) {
        expect(() => rule(s), throwsFormatException, reason: s);
      }
      final entries = [
        rule('EXAMPLE.ORG.', direct: true),
        rule('vpn.example.org'),
        rule('192.0.2.0/24'),
        rule('2001:db8::/32', direct: true),
      ];
      expect(
        () => UserRoute.encode([...entries, entries.first]),
        throwsFormatException,
      );
      final c = PVController(ProfileRepository());
      await c.saveRoutes(entries);
      final restored = PVController(ProfileRepository());
      await restored.load();
      expect(restored.routes.first.target, 'example.org');
      final x = restored.registry['xray-core']! as XrayAdapter;
      final config = jsonDecode(await x.generateConfig(vlessProfile()));
      final rules = config['routing']['rules'] as List;
      expect(rules.first['outboundTag'], 'dns-out');
      expect(rules[1]['domain'], ['domain:vpn.example.org']);
      expect(rules[1]['outboundTag'], 'proxy');
      expect(rules[2]['ip'], ['192.0.2.0/24']);
      expect(rules[3]['domain'], ['domain:example.org']);
      expect(rules[3]['outboundTag'], 'direct');
      expect(rules[4]['ip'], ['2001:db8::/32']);
      expect(
        await x.generateConfig(
          PVController.detector.detect(wgTestProfile()).toProfile(),
        ),
        isNot(contains('domain:example.org')),
      );
      await restored.saveRoutes([]);
      expect(await restored.repository.loadRoutes(), isEmpty);
      c.dispose();
      restored.dispose();
    },
  );
  testWidgets('Add and delete direct domain and IPv6 via visible controls', (
    t,
  ) async {
    final c = PVController(ProfileRepository());
    await t.pumpWidget(MaterialApp(home: RouteEditor(controller: c)));
    for (final target in ['test.example', '2001:db8::1']) {
      await t.enterText(find.byType(TextField), target);
      await t.tap(find.byKey(const ValueKey('route-mode-true')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('add-route')));
      await t.pumpAndSettle();
      expect(c.routes.single.direct, isTrue);
      expect(c.routes.single.target, target);
      await t.ensureVisible(find.byIcon(Icons.delete_outline));
      await t.tap(find.byIcon(Icons.delete_outline));
      await t.pumpAndSettle();
      expect(c.routes, isEmpty);
    }
    c.dispose();
  });
  test('Jitter ignores failed pairs and distinguishes zero from missing', () {
    final q = QualityWindow()..record(40);
    expect(q.jitter, isNull);
    q.record(40);
    expect(q.jitter, 0);
    q
      ..record(50)
      ..record(70);
    expect(q.jitter, 10);
    expect(q.ping, 50);
    q
      ..record(null)
      ..record(999);
    expect(q.jitter, 10);
    q.clear();
    expect(q.ping, isNull);
    expect(q.jitter, isNull);
  });
  test(
    'Four fresh active-path checks, no duplicate probes, reset on stop',
    () async {
      final fake = FakeBinding();
      final c = PVController(
        ProfileRepository(),
        primaryAdapter: XrayAdapter(binding: fake),
      );
      c.profiles.add(vlessProfile());
      c.selectedId = c.profiles.first.id;
      await c.connect();
      expect(c.linkState, PVLinkState.connected);
      await Future.wait([c.checkQuality(), c.checkQuality()]);
      expect(fake.delayProbeCalls, 4);
      expect(c.pingMs, 42);
      expect(c.jitterMs, 0);
      await c.disconnect();
      expect(c.pingMs, isNull);
      expect(c.jitterMs, isNull);
      c.dispose();
    },
  );
}
