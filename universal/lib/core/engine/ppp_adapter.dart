import 'dart:convert';
import 'dart:io';
import '../model/pv_profile.dart';
import 'apple_xray_binding.dart';
import 'openvpn_adapter.dart';
import 'session_adapter.dart';
import 'vpn_core_adapter.dart';
import 'xray_mobile_binding.dart';

/// PPP needs a carrier. Windows uses RAS. Android and Apple use the host's
/// packet interface and negotiate SSTP or IPsec before accepting any traffic.
class PppAdapter extends SessionAdapter {
  PppAdapter(super.repository, this.ask, {XrayMobileBinding? host})
    : host =
          host ??
          (Platform.isAndroid
              ? const MethodChannelXrayBinding()
              : AppleXrayBinding(ppp: true));

  final XrayMobileBinding host;
  final Future<Credentials?> Function(bool ipsec) ask;
  static const protocols = {'sstp', 'l2tp-ipsec'};

  @override
  String get id => 'packet-ppp';
  @override
  Future<VpnCoreCapabilities> probeCapabilities() async => VpnCoreCapabilities(
    engine: id,
    protocols: await host.isAvailable() ? protocols : {},
    features: const {'tun', 'ppp', 'ipv4'},
    version: 'Veepin 1.0.0',
  );
  @override
  Future<List<String>> validateProfile(PVProfile profile) async {
    final protocol = profile.engineRequirements['protocols'];
    final name = profile.endpoint ?? '';
    if (!protocols.contains(protocol) ||
        profile.protocol != protocol?.toUpperCase() ||
        name.length > 253 ||
        name
            .split('.')
            .any(
              (part) => !RegExp(
                r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$',
              ).hasMatch(part),
            )) {
      return ['Invalid PPP server or transport.'];
    }
    return [];
  }

  @override
  void cancelStart() {
    super.cancelStart();
    if (host case AppleXrayBinding apple) apple.cancelStart();
  }

  @override
  Future<void> launch(PVProfile profile) async {
    if ((await validateProfile(profile)).isNotEmpty) {
      throw const FormatException('Invalid PPP server.');
    }
    if (await host.isRunning()) {
      throw StateError('Stop the previous tunnel first.');
    }
    if (cancelled) return;
    final type = profile.engineRequirements['protocols']!;
    final ipsec = type == 'l2tp-ipsec';
    final credentials = await ask(ipsec);
    if (cancelled) return;
    if (credentials == null ||
        credentials.username.isEmpty ||
        credentials.password.isEmpty ||
        ipsec && credentials.keyPassword.isEmpty) {
      throw StateError('Sign-in cancelled.');
    }
    if (!await host.prepare()) throw StateError('VPN permission denied.');
    if (cancelled) return;
    // In-memory start options only. Never include these in saved profiles.
    final request = jsonEncode({
      'pvPpp': type,
      'server': profile.endpoint,
      'username': credentials.username,
      'password': credentials.password,
      if (ipsec) 'psk': credentials.keyPassword,
    });
    ownsSession = true;
    await host.start(request);
    if (!cancelled && !await host.isRunning()) {
      throw StateError('VPN startup failed.');
    }
  }

  @override
  Future<VpnConnectionState> readState() async => await host.isRunning()
      ? VpnConnectionState.connected
      : VpnConnectionState.disconnected;

  @override
  Future<void> terminate() => host.stop();
}
