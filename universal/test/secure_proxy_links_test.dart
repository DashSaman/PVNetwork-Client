import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/core/import/profile_detector.dart';
import 'package:vpn/core/engine/xray_config_builder.dart';
import 'package:vpn/core/engine/xray_adapter.dart';
import 'package:vpn/core/security/safe_error.dart';

void main() {
  final detector = ProfileDetector();
  Map<String, dynamic> build(String raw) =>
      const XrayConfigBuilder().buildMap(detector.detect(raw).toProfile());
  for (final scheme in ['https-proxy', 'socks5s', 'socks5+tls']) {
    test('$scheme keeps TLS and credentials, blocks unprotected UDP', () {
      final raw =
          '$scheme://test:a%3Ab@proxy.example:443?sni=cert.example#Example';
      final p = detector.detect(raw);
      expect(p.security, 'tls');
      expect(p.engineRequirements['engine'], 'xray');
      expect(p.name, 'Example');
      expect(
        XrayConfigBuilder.supportedProtocols,
        contains(p.engineRequirements['protocols']),
      );
      final config = build(raw);
      final outbound = config['outbounds'].first;
      expect(outbound['protocol'], scheme == 'https-proxy' ? 'http' : 'socks');
      expect(outbound['settings']['pass'], 'a:b');
      expect(
        outbound['streamSettings']['tlsSettings']['serverName'],
        'cert.example',
      );
      XrayAdapter.enforceEncryptedEndpoint(config);
      final rules = config['routing']['rules'];
      expect(rules.last['network'], 'udp');
      expect(rules.last['outboundTag'], 'block');
      expect(rules.first['outboundTag'], 'dns-out');
      expect(config['dns']['servers'], everyElement(startsWith('https://')));
      expect(sanitizeVpnText(raw), isNot(contains('test:a')));
      expect(detector.detectMany('$raw\n$raw').length, 2);
    });
    test('$scheme rejects malformed links and TLS downgrades', () {
      for (final address in [
        'proxy.example',
        'proxy.example:65536',
        'proxy.example:443?insecure=1',
        'proxy.example:443?security=none',
        'proxy.example:443?sni=a&sni=b',
        'proxy.example:443/path',
        'user:%0d%0a@proxy.example:443',
      ]) {
        expect(
          () => build('$scheme://$address'),
          throwsFormatException,
          reason: address,
        );
      }
    });
  }
  test('HTTPS subscription remains distinct from explicit CONNECT profile', () {
    expect(detector.detect('https://example.org/sub').protocol, 'Subscription');
    expect(
      detector.detect('https-proxy://example.org:443').subscriptionUrl,
      isNull,
    );
  });
  final key = Uri.encodeComponent(base64.encode(List.filled(32, 1)));
  final peer = Uri.encodeComponent(base64.encode(List.filled(32, 2)));
  final raw =
      'wireguard://$key@[2001:db8::1]:51820?address=10.4.0.3%2F32&publickey=$peer&dns=10.4.0.1&keepalive=25';
  test(
    'WireGuard URI and wg alias use full tunnel, verified peer and IPv6 endpoint',
    () {
      for (final scheme in ['wireguard', 'wg']) {
        final link = raw.replaceFirst('wireguard', scheme);
        final detected = detector.detect('$link#Test');
        expect(detected.name, 'Test');
        expect(detected.protocol, 'WireGuard');
        expect(detected.engineRequirements['engine'], 'xray');
        expect(detected.endpoint, '[2001:db8::1]:51820');
        final cfg = build(link);
        expect(cfg['outbounds'].first['protocol'], 'wireguard');
        expect(
          cfg['outbounds'].first['settings']['peers'].first['keepAlive'],
          25,
        );
        expect(
          cfg['routing']['rules'].any((r) => r['outboundTag'] == 'direct'),
          isFalse,
        );
        expect(sanitizeVpnText(link), isNot(contains(key)));
      }
    },
  );
  test('WireGuard URI rejects hooks, duplicate keys and partial routes', () {
    for (final arg in [
      '&postup=ignored',
      '&mtu=1500%0APreUp%20%3D%20test',
      '&dns=10.4.0.2',
      '&publicKey=$peer',
      '&allowedips=192.168.0.0%2F16',
      '&reserved=1,2,3',
    ]) {
      expect(
        () => detector.detect('$raw$arg'),
        throwsFormatException,
        reason: arg,
      );
    }
  });
}
