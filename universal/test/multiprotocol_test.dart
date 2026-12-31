import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/core/engine/xray_config_builder.dart';
import 'package:vpn/core/engine/xray_adapter.dart';
import 'package:vpn/core/import/profile_detector.dart';

String wgTestProfile() =>
    '''
[Interface]
Address = 10.77.0.2/32
PrivateKey = ${base64.encode(List.filled(32, 1))}
DNS = 10.77.0.1
MTU = 1380
[Peer]
PublicKey = ${base64.encode(List.filled(32, 2))}
PresharedKey = ${base64.encode(List.filled(32, 3))}
AllowedIPs = 0.0.0.0/0
Endpoint = example.org:51820
PersistentKeepalive = 25
''';

void main() {
  final detector = ProfileDetector();
  Map<String, dynamic> build(String raw) =>
      const XrayConfigBuilder().buildMap(detector.detect(raw).toProfile());

  test('WireGuard .conf uses a userspace peer and never bypasses private addresses', () {
    final raw = wgTestProfile();
    final config = build(raw);
    expect(detector.detect(raw).engineRequirements['engine'], 'xray');
    final proxy = config['outbounds'].first;
    expect(proxy['protocol'], 'wireguard');
    expect(proxy['settings']['noKernelTun'], isTrue);
    expect(proxy['settings']['mtu'], 1380);
    expect(proxy['settings']['peers'].first['keepAlive'], 25);
    expect(proxy['settings']['peers'].first['preSharedKey'], isNotEmpty);
    expect(config['dns']['servers'], ['10.77.0.1']);
    expect(config['outbounds'].last['settings']['address'], '10.77.0.1');
    expect(config['routing']['rules'].any((dynamic r) => r['outboundTag'] == 'direct'), isFalse);
  });

  test('WireGuard rejects bad keys, executable hooks, incorrect ports, split routes and ignored options', () {
    final raw = wgTestProfile();
    for (final config in [
      raw.replaceFirst('PrivateKey = ', 'PrivateKey = ???'),
      '$raw\nPostUp = something',
      raw.replaceFirst('51820', '65536'),
      raw.replaceFirst('0.0.0.0/0', '10.0.0.0/8'),
      raw.replaceFirst('DNS = ', 'Table = off\nDNS = '),
      raw.replaceFirst('10.77.0.1', 'invalid'),
      raw.replaceFirst('10.77.0.2/32', 'not-an-ip'),
      raw.replaceFirst('MTU = 1380', 'MTU = 1380\nMTU = 1370'),
    ]) {
      expect(() => build(config), throwsFormatException);
    }
  });

  test('a customer subscription is never executed as an HTTP proxy', () {
    final subscription = detector.detect('https://example.org:443/sub/private');
    expect(subscription.engineRequirements['engine'], 'subscription');
    expect(() => build(subscription.rawSource), throwsFormatException);
  });

  test('Hysteria2 preserves auth, rejects unverified TLS and unimplemented transport fields', () {
    final out = build('hy2://user%3Apass@server.example?sni=cert.example')['outbounds'].first;
    expect(out['settings']['version'], 2);
    expect(out['streamSettings']['hysteriaSettings']['auth'], 'user:pass');
    expect(out['streamSettings']['tlsSettings']['serverName'], 'cert.example');
    expect(() => build('hy2://pass@server.example?insecure=1'), throwsFormatException);
    expect(() => build('hy2://pass@server.example?obfs=salamander'), throwsFormatException);
  });

  test('mobile VPN rejects plaintext and disabled certificate verification', () {
    for (final raw in [
      'socks5://example.org:1080',
      'vless://demo@127.0.0.1:8080',
      'trojan://demo@server.example:443?allowInsecure=1',
    ]) {
      expect(() => XrayAdapter.enforceEncryptedEndpoint(build(raw)), throwsFormatException);
    }
    XrayAdapter.enforceEncryptedEndpoint(build(wgTestProfile()));
    XrayAdapter.enforceEncryptedEndpoint(build('hy2://auth@host.example'));
  });

  test('V2Ray multiline import keeps all entries, including base64 lists', () {
    const data = 'trojan://demo@a.example:443\nvless://demo@b.example:443?security=tls';
    for (final raw in [data, base64.encode(utf8.encode(data))]) {
      final result = detector.detectMany(raw);
      expect(result.map((r) => r.protocol), ['Trojan', 'VLESS']);
    }
    expect(detector.detectMany(wgTestProfile()), hasLength(1));
    expect(() => detector.detectMany('$data\nbad-entry'), throwsFormatException);
  });

  test('legacy endpoints are routed only to their own engine', () {
    for (final scheme in ['sstp', 'ikev2', 'l2tp-ipsec']) {
      final result = detector.detect('$scheme://vpn.example.org');
      expect(result.engineRequirements['engine'], 'windows-ras');
      expect(result.endpoint, 'vpn.example.org');
    }
    expect(() => detector.detect('pptp://vpn.example.org'), throwsFormatException);
    expect(() => detector.detect('sstp://user:pass@vpn.example.org'), throwsFormatException);
  });
}
