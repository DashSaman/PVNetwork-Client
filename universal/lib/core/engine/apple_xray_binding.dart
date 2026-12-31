import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'xray_mobile_binding.dart';

/// OpenVPN and Xray share one provider. Only an attempt that reserved an idle
/// provider may ask it to stop. Never stop an existing OS or OpenVPN session.
class AppleXrayBinding implements XrayMobileBinding {
  AppleXrayBinding({
    this.ppp = false,
    this.channel = const MethodChannel('com.pvnetwork.vpn/openvpn'),
    this.poll = const Duration(milliseconds: 300),
    this.deadline = const Duration(seconds: 45),
  });
  final MethodChannel channel;
  final bool ppp;
  final Duration poll, deadline;
  bool _owns = false;
  bool _cancelled = false;

  @override
  String get bindingId => 'apple-packet-flow';
  Future<T?> _call<T>(String name, [Object? arguments]) => channel
      .invokeMethod<T>(name, arguments)
      .timeout(const Duration(seconds: 12));
  Future<String?> _stage() => _call<String>('stage');

  @override
  Future<bool> isAvailable() async => await _call<bool>('available') == true;
  @override
  Future<String> version() async => 'Xray 5ca6f4b / NetworkExtension';
  @override
  Future<bool> prepare() => isAvailable();

  // Full native validation is performed inside the extension at start.
  @override
  Future<bool> validateConfig(String config) async {
    try {
      final doc = jsonDecode(config) as Map;
      if (ppp) {
        return const {'sstp', 'l2tp-ipsec'}.contains(doc['pvPpp']) &&
            doc['server'] is String &&
            doc['username'] is String &&
            doc['password'] is String &&
            (doc['pvPpp'] == 'sstp'
                ? !doc.containsKey('psk')
                : doc['psk'] is String);
      }
      final inbound = (doc['inbounds'] as List).single as Map;
      final out = (doc['outbounds'] as List).first as Map;
      final settings = inbound['settings'] as Map;
      return inbound['protocol'] == 'tun' &&
          settings['name'] == 'pvpacket' &&
          settings['mtu'] == 1500 &&
          !settings.containsKey('autoSystemRoutingTable') &&
          !settings.containsKey('autoOutboundsInterface') &&
          out['tag'] == 'proxy' &&
          const {
            'vless',
            'vmess',
            'trojan',
            'shadowsocks',
            'hysteria',
            'wireguard',
          }.contains(out['protocol']) &&
          (doc['outbounds'] as List).any(
            (o) => o['tag'] == 'dns-out' && o['protocol'] == 'dns',
          );
    } catch (_) {
      return false;
    }
  }

  void cancelStart() => _cancelled = true;
  @override
  Future<void> start(String config, {int tunFd = -1}) async {
    _cancelled = false;
    if (_owns ||
        !await validateConfig(config) ||
        await _stage() != 'disconnected') {
      throw StateError(
        'Check the profile and stop any existing PVNetwork session.',
      );
    }
    if (_cancelled) throw StateError('Connection cancelled.');
    _owns = true;
    final ok = await channel
        .invokeMethod<bool>('connect', {'engine': 'xray', 'config': config})
        .timeout(const Duration(seconds: 60));
    if (ok != true) {
      _owns = false;
      throw StateError('VPN permission or startup was declined.');
    }
    final timer = Stopwatch()..start();
    while (!_cancelled && timer.elapsed < deadline) {
      final stage = await _stage();
      if (stage == 'connected') return;
      if (stage == 'disconnecting' ||
          (stage == 'disconnected' && timer.elapsed.inSeconds >= 3)) {
        break;
      }
      await Future<void>.delayed(poll);
    }
    throw StateError('The Apple packet tunnel did not connect.');
  }

  @override
  Future<void> stop() async {
    if (!_owns) return;
    await _call<void>('disconnect');
    final timer = Stopwatch()..start();
    while (await _stage() != 'disconnected') {
      if (timer.elapsed.inSeconds >= 10) {
        throw StateError('VPN stop was not confirmed.');
      }
      await Future<void>.delayed(poll);
    }
    _owns = false;
  }

  @override
  Future<bool> isRunning() async =>
      _owns && const {'connected', 'connecting'}.contains(await _stage());
  Future<int> _counter(String name) async {
    final data = await _call<String>('status');
    if (data == null) return 0;
    return (jsonDecode(data) as Map)[name] as int? ?? 0;
  }

  @override
  Future<int> queryUplink() => _counter('byte_out');
  @override
  Future<int> queryDownlink() => _counter('byte_in');
  @override
  Future<void> resetStats() async {
    await _call<String>('reset');
  }

  @override
  Future<int> measureDelay(String url) async {
    if (!_owns || url != 'https://www.gstatic.com/generate_204') return -1;
    return int.tryParse(await _call<String>('probe') ?? '') ?? -1;
  }

  @override
  Future<void> initEnvironment(
    String assetLocation,
    String configLocation,
  ) async {}
}
