import 'dart:io';
import 'package:flutter/services.dart';
import 'package:openvpn_flutter/openvpn_flutter.dart';
import '../model/pv_profile.dart';
import 'session_adapter.dart';
import 'vpn_core_adapter.dart';

typedef Credentials = ({String username, String password, String keyPassword});
typedef AskCredentials = Future<Credentials?> Function(bool userPass, bool keyPass);

/// Restrict imports to self-contained client profiles. Rebuild directives
/// from the allowlist so file reads, scripts, includes and management sockets
/// cannot be enabled through alternate quoting or --option syntax.
class OpenVpnProfile {
  OpenVpnProfile(this.config, this.userPass, this.keyPass);
  final String config;
  final bool userPass, keyPass;
  static const _inline = {'ca', 'cert', 'key', 'tls-auth', 'tls-crypt', 'tls-crypt-v2', 'extra-certs'};
  static const _options = {
    'client',
    'tls-client',
    'pull',
    'dev',
    'proto',
    'remote',
    'remote-random',
    'resolv-retry',
    'nobind',
    'persist-key',
    'persist-tun',
    'remote-cert-tls',
    'verify-x509-name',
    'tls-version-min',
    'tls-version-max',
    'tls-cipher',
    'tls-ciphersuites',
    'cipher',
    'data-ciphers',
    'data-ciphers-fallback',
    'auth',
    'auth-user-pass',
    'auth-nocache',
    'key-direction',
    'verb',
    'mute',
    'keepalive',
    'ping',
    'ping-restart',
    'ping-timer-rem',
    'connect-retry',
    'connect-retry-max',
    'connect-timeout',
    'explicit-exit-notify',
    'reneg-sec',
    'sndbuf',
    'rcvbuf',
    'tun-mtu',
    'mssfix',
    'redirect-gateway',
    'redirect-private',
    'dhcp-option',
    'route',
    'route-ipv6',
    'route-nopull',
    'block-outside-dns',
    'fast-io',
    'float',
    'mute-replay-warnings',
    'remote-random-hostname',
  };
  static OpenVpnProfile parse(String raw) {
    final lines = <String>[];
    final tags = <String>{};
    String? block;
    bool client = false, remote = false, verifies = false, user = false;
    if (raw.length > 2 * 1024 * 1024 || raw.contains(RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f]'))) {
      throw const FormatException('Invalid OpenVPN file.');
    }
    for (final part in raw.replaceAll('\r\n', '\n').split('\n')) {
      if (part.contains('\r') || part.contains('\\')) throw const FormatException('Invalid OpenVPN line.');
      final line = part.trim();
      if (block != null) {
        if (line == '</$block>') {
          block = null;
        } else if (line.contains('<') || line.contains('>')) {
          throw const FormatException('Invalid inline certificate.');
        }
        lines.add(line);
        continue;
      }
      if (line.isEmpty || line.startsWith('#') || line.startsWith(';')) continue;
      if (line.startsWith('<')) {
        final tag = RegExp(r'^<([a-z0-9-]+)>$').firstMatch(line)?.group(1);
        if (tag == null || !_inline.contains(tag) || !tags.add(tag)) {
          throw const FormatException('Use inline CA, certificates and keys only.');
        }
        block = tag;
        lines.add(line);
        continue;
      }
      final fields = line.split(RegExp(r'[ \t]+'));
      final name = fields.first;
      if (!_options.contains(name)) throw const FormatException('Unsupported OpenVPN directive.');
      if (name == 'dev' && !RegExp(r'^dev\s+tun[0-9]*$').hasMatch(line)) {
        throw const FormatException('OpenVPN requires a TUN device.');
      }
      if (name == 'auth-user-pass') {
        if (fields.length != 1) throw const FormatException('Enter credentials inside PVNetwork.');
        user = true;
      }
      if (name == 'client' || name == 'tls-client') client = true;
      if (name == 'remote' && fields.length >= 2) remote = true;
      if (name == 'remote-cert-tls' && fields.length == 2 && fields[1] == 'server') verifies = true;
      if (name == 'verify-x509-name' && fields.length >= 2) verifies = true;
      if (name.contains('cipher') && line.toLowerCase().contains('none')) {
        throw const FormatException('Unencrypted OpenVPN profiles are disabled.');
      }
      if (name == 'verb' || name == 'mute') continue;
      lines.add(line);
    }
    if (block != null ||
        !client ||
        !remote ||
        !verifies ||
        !tags.contains('ca') ||
        tags.contains('cert') != tags.contains('key') ||
        (!user && !tags.contains('cert'))) {
      throw const FormatException(
        'Use a self-contained client profile with CA, server verification and credentials or a client certificate.',
      );
    }
    lines.add('verb 1');
    return OpenVpnProfile(
      '${lines.join('\n')}\n',
      user,
      raw.contains('ENCRYPTED PRIVATE KEY') || raw.contains('Proc-Type: 4,ENCRYPTED'),
    );
  }
}

class OpenVpnAdapter extends SessionAdapter {
  OpenVpnAdapter(super.repository, this.ask, {OpenVPN? plugin, bool? android})
    : _plugin = plugin ?? OpenVPN(),
      _android = android ?? Platform.isAndroid;
  final OpenVPN _plugin;
  final bool _android;
  final AskCredentials ask;
  static const _ios = MethodChannel('com.pvnetwork.vpn/openvpn');
  @override
  String get id => 'openvpn';
  @override
  Future<VpnCoreCapabilities> probeCapabilities() async {
    if (_android && !_plugin.initialized) {
      await _plugin
          .initialize(localizedDescription: 'PVNetwork', showTrafficInNotification: false)
          .timeout(const Duration(seconds: 8));
    }
    final enabled =
        _android ||
        ((Platform.isIOS || Platform.isMacOS) && await _ios.invokeMethod<bool>('available') == true);
    return VpnCoreCapabilities(
      engine: id,
      protocols: enabled ? {'openvpn'} : {},
      features: const {'tun', 'stats'},
      version: _android ? 'openvpn_flutter 2.0.2' : 'OpenVPNAdapter 0.8.0',
    );
  }

  @override
  Future<List<String>> validateProfile(PVProfile profile) async {
    try {
      await generateConfig(profile);
      return [];
    } on FormatException catch (e) {
      return [e.message];
    }
  }

  @override
  Future<String> generateConfig(PVProfile profile) async =>
      OpenVpnProfile.parse(await super.generateConfig(profile)).config;
  @override
  Future<void> launch(PVProfile profile) async {
    final parsed = OpenVpnProfile.parse(profile.rawSource);
    Credentials? auth;
    if (parsed.userPass || parsed.keyPass) {
      auth = await ask(parsed.userPass, parsed.keyPass);
      if (auth == null || cancelled) throw StateError('Sign-in cancelled.');
    }
    if (_android && !await _plugin.requestPermissionAndroid()) {
      throw PlatformException(code: 'vpn-permission');
    }
    if (cancelled) return;
    if (await readState() != VpnConnectionState.disconnected) {
      throw StateError('An OpenVPN session is already running. Stop it in system settings.');
    }
    if (cancelled) return;
    ownsSession = true;
    final ok = _android
        ? await _plugin
              .connect(
                parsed.config,
                'PVNetwork',
                username: auth?.username,
                password: auth?.password,
                privateKeyPassword: auth?.keyPassword,
              )
              .timeout(const Duration(seconds: 15))
        : await _ios
              .invokeMethod<bool>('connect', {
                'config': parsed.config,
                'username': auth?.username,
                'password': auth?.password,
                'privateKeyPassword': auth?.keyPassword,
              })
              .timeout(const Duration(seconds: 60));
    if (ok != true) throw StateError('OpenVPN could not start.');
  }

  @override
  Future<VpnConnectionState> readState() async {
    final stage = _android
        ? await _plugin.stage()
        : VPNStage.fromRaw(await _ios.invokeMethod<String>('stage'));
    if (stage == VPNStage.connected) return VpnConnectionState.connected;
    if (stage == VPNStage.disconnected || stage == VPNStage.denied) return VpnConnectionState.disconnected;
    if (stage == VPNStage.error || stage == VPNStage.auth_failed) return VpnConnectionState.error;
    return VpnConnectionState.connecting;
  }

  @override
  Future<void> terminate() async {
    if (_android) {
      await _plugin.disconnect();
    } else {
      await _ios.invokeMethod<void>('disconnect');
    }
  }

  @override
  Future<VpnCoreStatistics> getStatistics() async {
    final status = _android
        ? await _plugin.status()
        : VpnStatus.fromNative(await _ios.invokeMethod<Object>('status'));
    return VpnCoreStatistics(
      startedAt: status.connectedOn ?? startedAt,
      uploadBytes: int.tryParse(status.byteOut ?? '') ?? 0,
      downloadBytes: int.tryParse(status.byteIn ?? '') ?? 0,
    );
  }
}
