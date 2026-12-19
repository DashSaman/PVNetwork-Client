import 'dart:async';
import 'dart:io';
import 'dart:convert';
import '../model/pv_profile.dart';
import 'openvpn_adapter.dart';
import 'session_adapter.dart';
import 'vpn_core_adapter.dart';

/// OpenVPN 2.6 x64 runs from the application directory. The private control
/// pipe carries the profile once. Closing it signals graceful teardown.
class WindowsOpenVpnAdapter extends SessionAdapter {
  WindowsOpenVpnAdapter(super.repository, this.ask, {Directory? directory})
    : directory = directory ?? File(Platform.resolvedExecutable).parent;
  final Directory directory;
  final AskCredentials ask;
  Process? _process;
  VpnConnectionState _stage = VpnConnectionState.disconnected;

  @override
  String get id => 'openvpn';
  @override
  Future<VpnCoreCapabilities> probeCapabilities() async {
    final available =
        Platform.isWindows &&
        await File('${directory.path}/pvwin.exe').exists() &&
        await File('${directory.path}/openvpn/openvpn.exe').exists() &&
        await File('${directory.path}/openvpn/wintun.dll').exists();
    return VpnCoreCapabilities(
      engine: id,
      protocols: available ? {'openvpn'} : {},
      features: const {'tun'},
      version: 'OpenVPN 2.6.20',
    );
  }

  static String prepareConfig(OpenVpnProfile parsed, Credentials? auth) {
    if (parsed.keyPass) throw const FormatException('Passphrase-protected keys are unavailable on Windows.');
    if (!parsed.userPass) return parsed.config;
    if (auth == null ||
        [
          auth.username,
          auth.password,
        ].any((s) => s.isEmpty || utf8.encode(s).length > 120 || RegExp(r'[\x00-\x1f<>]').hasMatch(s))) {
      throw const FormatException('Invalid OpenVPN credentials.');
    }
    return parsed.config
        .split('\n')
        .map(
          (line) => line == 'auth-user-pass'
              ? '<auth-user-pass>\n${auth.username}\n${auth.password}\n</auth-user-pass>'
              : line,
        )
        .join('\n');
  }

  @override
  Future<List<String>> validateProfile(PVProfile profile) async {
    try {
      final parsed = OpenVpnProfile.parse(await generateConfig(profile));
      if (parsed.keyPass) return ['Passphrase-protected keys are unavailable on Windows.'];
      return [];
    } on FormatException catch (e) {
      return [e.message];
    }
  }

  @override
  Future<void> launch(PVProfile profile) async {
    final parsed = OpenVpnProfile.parse(profile.rawSource);
    final auth = parsed.userPass ? await ask(true, false) : null;
    if (cancelled) return;
    if (parsed.userPass && auth == null) throw StateError('Sign-in cancelled.');
    final config = prepareConfig(parsed, auth);
    final p = await Process.start('${directory.path}/pvwin.exe', [
      'openvpn',
    ], workingDirectory: directory.path);
    _process = p;
    ownsSession = true;
    _stage = VpnConnectionState.connecting;
    p.stderr.drain<void>();
    p.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            if (!identical(_process, p)) return;
            _stage = switch (line) {
              'connected' => VpnConnectionState.connected,
              'reconnecting' => VpnConnectionState.reconnecting,
              _ => VpnConnectionState.error,
            };
          },
          onDone: () {
            if (identical(_process, p)) _stage = VpnConnectionState.disconnected;
          },
          onError: (Object _) {
            if (identical(_process, p)) _stage = VpnConnectionState.error;
          },
        );
    p.stdin.writeln(jsonEncode(config));
    await p.stdin.flush().timeout(const Duration(seconds: 8));
  }

  @override
  Future<VpnConnectionState> readState() async => _stage;
  @override
  Future<void> terminate() async {
    final p = _process;
    if (p != null) {
      await p.stdin.close().catchError((_) {});
      await p.exitCode.timeout(const Duration(seconds: 12));
      _process = null;
    }
    _stage = VpnConnectionState.disconnected;
  }
}
