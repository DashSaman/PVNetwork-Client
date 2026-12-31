// Run with flutter test tool/windows_engine_test.dart after building pvwin.
// No administrator access needed: the test never calls start().
import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/core/engine/windows_xray_binding.dart';
import 'package:vpn/core/engine/xray_config_builder.dart';
import 'package:vpn/core/import/profile_detector.dart';

void main() {
  test('bundled OpenVPN parses stdin and exits without opening a tunnel or forwarding logs', () async {
    final bin = Directory(Platform.environment['PV_WIN_BIN']!).absolute;
    final p = await Process.start('${bin.path}/pvwin.exe', ['openvpn'], workingDirectory: bin.path);
    final out = p.stdout.transform(utf8.decoder).join();
    final err = p.stderr.transform(utf8.decoder).join();
    p.stdin.writeln(jsonEncode('client\n<auth-user-pass>\nexample\nfake\n</auth-user-pass>\nshow-ciphers\n'));
    await p.stdin.close();
    expect(await p.exitCode.timeout(const Duration(seconds: 12)), 0);
    expect(await out, isEmpty);
    expect(await err, isEmpty);
  });
  test('Windows helper accepts eight fixtures, WireGuard and Hysteria2 and closes on stop', () async {
    final b = WindowsXrayBinding(directory: Directory(Platform.environment['PV_WIN_BIN']!).absolute);
    expect(await b.isAvailable(), isTrue);
    try {
      expect(await b.version(), isNotEmpty);
      final cases = Directory(Platform.environment['PV_FIXTURES']!).listSync().whereType<File>();
      expect(cases.length, 8);
      for (final file in cases) {
        expect(await b.validateConfig(await file.readAsString()), isTrue, reason: file.path);
      }
      final wg = ProfileDetector().detect('''
[Interface]
Address = 10.77.0.2/32
PrivateKey = ${base64.encode(List.filled(32, 1))}
DNS = 10.77.0.1
[Peer]
PublicKey = ${base64.encode(List.filled(32, 2))}
AllowedIPs = 0.0.0.0/0
Endpoint = example.org:51820
''').toProfile();
      expect(await b.validateConfig(const XrayConfigBuilder().build(wg)), isTrue);
      final hy2 = ProfileDetector()
          .detect('hy2://synthetic@vpn.example.org:443?sni=vpn.example.org')
          .toProfile();
      expect(await b.validateConfig(const XrayConfigBuilder().build(hy2)), isTrue);
      expect(await b.isRunning(), isFalse);
    } finally {
      await b.stop();
    }
  });
}
