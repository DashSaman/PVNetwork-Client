import 'dart:convert';
import 'dart:io';
import 'package:vpn/core/engine/xray_config_builder.dart';
import 'package:vpn/core/import/profile_detector.dart';

void main(List<String> args) {
  final dir = Directory(args.single)..createSync(recursive: true);
  final profiles = {
    'trojan-xhttp':
        'trojan://synthetic@vpn.example.com:443?security=tls&type=xhttp&path=%2Fpvtest',
    'https-connect':
        'https-proxy://synthetic:local-test@vpn.example.com:8443#HTTPS',
    'socks-tls': 'socks5s://synthetic:local-test@vpn.example.com:1080#SOCKS',
    'hysteria2': 'hy2://synthetic@vpn.example.com:443?sni=vpn.example.com',
    'wireguard':
        '''
[Interface]
Address = 10.77.0.2/32
PrivateKey = ${base64.encode(List.filled(32, 1))}
DNS = 10.77.0.1
[Peer]
PublicKey = ${base64.encode(List.filled(32, 2))}
AllowedIPs = 0.0.0.0/0
Endpoint = 127.0.0.1:51820
''',
  };
  profiles.forEach((name, raw) {
    final profile = ProfileDetector().detect(raw).toProfile();
    final data = const XrayConfigBuilder().build(profile);
    File('${dir.path}/$name.json').writeAsStringSync(data);
  });
}
