import 'package:flutter/services.dart';
import '../model/pv_profile.dart';
import 'openvpn_adapter.dart';
import 'session_adapter.dart';
import 'vpn_core_adapter.dart';

/// Android VpnManager (API 33+) and Apple Personal VPN support EAP with a
/// system-trusted server certificate. Credentials are collected interactively.
class Ikev2Adapter extends SessionAdapter {
  Ikev2Adapter(
    super.repository,
    this.ask, {
    this.channel = const MethodChannel('com.pvnetwork.vpn/ikev2'),
  });

  final AskCredentials ask;
  final MethodChannel channel;

  @override
  String get id => 'system-ikev2';

  @override
  Future<VpnCoreCapabilities> probeCapabilities() async {
    final available = await channel
        .invokeMethod<bool>('available')
        .timeout(const Duration(seconds: 8));
    return VpnCoreCapabilities(
      engine: id,
      protocols: available == true ? {'ikev2'} : {},
      features: const {'tun', 'eap'},
      version: 'OS',
    );
  }

  @override
  Future<List<String>> validateProfile(PVProfile profile) async {
    final host = profile.endpoint ?? '';
    final labels = host.split('.');
    if (profile.protocol != 'IKEV2' ||
        profile.engineRequirements['protocols'] != 'ikev2' ||
        host.length > 253 ||
        labels.any(
          (label) => !RegExp(
            r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$',
          ).hasMatch(label),
        )) {
      return ['Use an IKEv2 server name with a system-trusted certificate.'];
    }
    return [];
  }

  @override
  Future<void> launch(PVProfile profile) async {
    if ((await validateProfile(profile)).isNotEmpty) {
      throw const FormatException('Invalid IKEv2 server.');
    }
    final state = await readState();
    if (state != VpnConnectionState.disconnected &&
        state != VpnConnectionState.error) {
      throw StateError('Stop the previous system VPN before starting another.');
    }
    if (cancelled) return;
    final credentials = await ask(true, false);
    if (cancelled) return;
    if (credentials == null ||
        credentials.username.isEmpty ||
        credentials.password.isEmpty) {
      throw StateError('Sign-in cancelled.');
    }
    ownsSession = true;
    final ok = await channel
        .invokeMethod<bool>('connect', {
          'server': profile.endpoint,
          'username': credentials.username,
          'password': credentials.password,
        })
        .timeout(const Duration(seconds: 60));
    if (ok != true) {
      throw StateError('The system declined the IKEv2 connection.');
    }
  }

  @override
  Future<VpnConnectionState> readState() async {
    final state = await channel
        .invokeMethod<String>('stage')
        .timeout(const Duration(seconds: 6));
    return switch (state) {
      'connected' => VpnConnectionState.connected,
      'connecting' => VpnConnectionState.connecting,
      'disconnecting' => VpnConnectionState.disconnecting,
      'disconnected' => VpnConnectionState.disconnected,
      'failed' => VpnConnectionState.error,
      _ => throw StateError('System VPN state unavailable.'),
    };
  }

  @override
  Future<void> terminate() => channel.invokeMethod<void>('disconnect');
}
