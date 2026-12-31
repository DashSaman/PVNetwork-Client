import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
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
      // Common in cross-platform exports. Consume only this exact hint.
      // A separate block-outside-dns directive keeps its original semantics.
      if (name == 'ignore-unknown-option' &&
          fields.length == 2 && fields[1] == 'block-outside-dns') {
        continue;
      }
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

typedef OpenVpnLogin = ({Credentials credentials, bool remember});
typedef OpenVpnLoginPrompt = Future<OpenVpnLogin?> Function();

enum OpenVpnIssue { login, certificate, network, permission, write }

/// One login per immutable profile. A successful handshake is required before
/// saving. Private key passphrases remain interactive and never enter storage.
abstract class OpenVpnSession extends SessionAdapter {
  OpenVpnSession(super.repository, this.ask, {this.loginPrompt});
  final AskCredentials ask;
  final OpenVpnLoginPrompt? loginPrompt;
  final _retry = <String>{};
  OpenVpnIssue? issue;
  String? _usedLogin;
  ({String id, String? value})? _pending;

  Future<Credentials?> credentialsFor(PVProfile profile, OpenVpnProfile parsed) async {
    if (!parsed.userPass && !parsed.keyPass) return null;
    final prompt = loginPrompt;
    if (parsed.keyPass || prompt == null) return ask(parsed.userPass, parsed.keyPass);
    final id = profile.id;
    final binding = sha256.convert(utf8.encode(parsed.config)).toString();
    if (!_retry.contains(id)) {
      try {
        final saved = await repository.readOpenVpnLogin(id);
        if (saved != null) {
          final record = jsonDecode(saved);
          if (record is Map && record['binding'] == binding &&
              record['username'] is String && record['password'] is String &&
              record['username'].isNotEmpty && record['password'].isNotEmpty) {
            _usedLogin = id;
            return (username: record['username'] as String, password: record['password'] as String, keyPassword: '');
          }
        }
      } catch (_) {
        // A locked keychain or corrupt login must not prevent manual entry.
      }
    }
    if (cancelled) return null;
    final choice = await prompt();
    if (choice == null || cancelled) return null;
    final auth = choice.credentials;
    _pending = (id: id, value: choice.remember ? jsonEncode({
      'binding': binding, 'username': auth.username, 'password': auth.password,
    }) : null);
    return auth;
  }

  Future<void> rejectSavedLogin() async {
    issue = OpenVpnIssue.login;
    final id = _usedLogin;
    if (id == null) return;
    _retry.add(id);
    try { await repository.forgetOpenVpnLogin(id); } catch (_) {}
  }

  @override
  Future<void> start(PVProfile profile) async {
    issue = null;
    try {
      await super.start(profile);
      if (cancelled || state != VpnConnectionState.connected) return;
      final save = _pending;
      if (save == null) return;
      try {
        if (save.value == null) {
          await repository.forgetOpenVpnLogin(save.id);
        } else {
          await repository.saveOpenVpnLogin(save.id, save.value!);
        }
        _retry.remove(save.id);
      } catch (_) {
        // Keep a working tunnel even when secure storage is unavailable.
        _retry.add(save.id);
        issue = OpenVpnIssue.write;
      }
    } catch (error) {
      if (!cancelled) await recordFailure(error);
      rethrow;
    } finally {
      _pending = null;
      _usedLogin = null;
    }
  }

  Future<void> recordFailure(Object error) async {
    if (error is TimeoutException) {
      issue = OpenVpnIssue.network;
    } else if (_usedLogin != null && ownsSession) {
      // Some desktop backends cannot distinguish an authentication failure.
      _retry.add(_usedLogin!);
    }
  }
}

class OpenVpnAdapter extends OpenVpnSession {
  OpenVpnAdapter(super.repository, super.ask, {super.loginPrompt, OpenVPN? plugin, bool? android})
    : _plugin = plugin ?? OpenVPN(),
      _android = android ?? Platform.isAndroid;
  final OpenVPN _plugin;
  final bool _android;
  bool _startedAndroid = false;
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
    _startedAndroid = false;
    final parsed = OpenVpnProfile.parse(profile.rawSource);
    Credentials? auth;
    if (parsed.userPass || parsed.keyPass) {
      auth = await credentialsFor(profile, parsed);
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
    _startedAndroid = _android;
  }

  @override
  Future<void> recordFailure(Object error) async {
    if (!_android) return super.recordFailure(error);
    if (error is PlatformException && error.code == 'vpn-permission') {
      issue = OpenVpnIssue.permission;
      return;
    }
    if (!ownsSession || !_startedAndroid || issue != null) return;
    // AUTH_FAILED can change to DISCONNECTED between polls. Classify only
    // this attempt's diagnostic, never log or display the raw string.
    String detail = '';
    try {
      detail = (await _plugin.lastError().timeout(const Duration(seconds: 1)) ?? '').trim();
    } catch (_) {
      // A missing diagnostic is not evidence of a bad login.
    }
    if (RegExp(r'^(?:AUTH_FAILED\b|Authentication failed\b)', caseSensitive: false).hasMatch(detail)) {
      await rejectSavedLogin();
    } else if (RegExp(r'VERIFY ERROR|certificate verify failed|certificate has expired', caseSensitive: false).hasMatch(detail)) {
      issue = OpenVpnIssue.certificate;
    } else if (error is TimeoutException ||
        RegExp(r'network is unreachable|connection refused|timed out|TLS key negotiation failed|cannot resolve host', caseSensitive: false).hasMatch(detail)) {
      issue = OpenVpnIssue.network;
    }
  }

  @override
  Future<VpnConnectionState> readState() async {
    final stage = _android
        ? await _plugin.stage()
        : VPNStage.fromRaw(await _ios.invokeMethod<String>('stage'));
    if (stage == VPNStage.connected) return VpnConnectionState.connected;
    if (stage == VPNStage.disconnected || stage == VPNStage.denied) return VpnConnectionState.disconnected;
    if (stage == VPNStage.auth_failed && ownsSession) await rejectSavedLogin();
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
