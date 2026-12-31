import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../model/pv_profile.dart';
import '../storage/profile_repository.dart';
import '../security/safe_error.dart';
import 'vpn_core_adapter.dart';
import 'xray_config_builder.dart';
import 'custom_routes.dart';
import 'quality.dart';
import 'xray_mobile_binding.dart';
import 'apple_xray_binding.dart';

/// First-party Xray-core adapter. All platform interaction goes through
/// [XrayMobileBinding]; the adapter itself is pure Dart and unit-testable.
class XrayAdapter implements VpnCoreAdapter {
  String directRegion = 'off';
  List<UserRoute> userRoutes = const [];
  XrayAdapter({
    XrayMobileBinding? binding,
    this._builder = const XrayConfigBuilder(),
    this._repository,
  })  : _binding = binding ?? (Platform.isIOS || Platform.isMacOS
          ? AppleXrayBinding() : const MethodChannelXrayBinding());

  void cancelStart() {
    if (_binding case AppleXrayBinding apple) apple.cancelStart();
  }

  final XrayMobileBinding _binding;
  final XrayConfigBuilder _builder;
  final ProfileRepository? _repository;

  final StreamController<VpnCoreEvent> _events = StreamController<VpnCoreEvent>.broadcast();
  VpnConnectionState _state = VpnConnectionState.disconnected;
  DateTime? _startedAt;
  int? _lastLatencyMs;
  DateTime? _lastLatencyProbeAt;
  Future<int>? _latencyProbe;
  int _latencyEpoch = 0;
  final _samples = QualityWindow();
  bool _probesEnabled = false;
  set probesEnabled(bool value) {
    if (_probesEnabled == value) return;
    _probesEnabled = value;
    ++_latencyEpoch;
    _samples.clear();
    _lastLatencyMs = null;
    _lastLatencyProbeAt = null;
    _latencyProbe = null;
  }
  String? _lastError;

  /// Control endpoint used by the host UI (generate_204 probe).
  static const probeUrl = 'https://www.gstatic.com/generate_204';

  @override
  String get id => 'xray-core';

  @override
  Stream<VpnCoreEvent> get events => _events.stream;

  VpnConnectionState get state => _state;

  void _transition(VpnConnectionState next, {String? message}) {
    _state = next;
    if (!_events.isClosed) _events.add(VpnCoreEvent(next, message: message));
  }

  bool _satisfiesRequirements(PVProfile profile) {
    final required = profile.engineRequirements['engine'];
    if (profile.protocol == 'WireGuard' && required == 'wireguard' && profile.sourceType == 'file:conf') return true;
    if (required == null || required.isEmpty) return true;
    return required == 'xray' || required == 'xray-json' || required == 'generic';
  }

  @override
  Future<VpnCoreCapabilities> probeCapabilities() async {
    if (!await _binding.isAvailable()) {
      return const VpnCoreCapabilities(
        engine: 'xray-core (native core unavailable)',
        protocols: <String>{},
        features: <String>{},
        version: 'unavailable',
      );
    }
    final version = await _binding.version();
    return VpnCoreCapabilities(
      engine: 'xray-core',
      protocols: Set<String>.from(XrayConfigBuilder.supportedProtocols)
        ..removeAll(_binding is AppleXrayBinding || Platform.isAndroid
            ? const {'socks', 'socks5', 'http', 'https'} : const <String>{}),
      features: const <String>{'tun', 'stats', 'measureDelay', 'reality', 'shadowsocks'},
      version: version,
    );
  }

  @override
  Future<List<String>> validateProfile(PVProfile profile) async {
    final issues = <String>[];
    if (!_satisfiesRequirements(profile)) {
      issues.add(
          'Profile requires engine "${profile.engineRequirements['engine']}", which Xray cannot serve. Import it once a matching adapter is enabled.');
      return issues;
    }
    if (profile.engineRequirements['protocols'] case final needed?) {
      final supported = XrayConfigBuilder.supportedProtocols;
      final missing = needed.split(',').where((s) => s.trim().isNotEmpty && !supported.contains(s.trim())).toList();
      if (missing.isNotEmpty) issues.add('Protocol(s) not supported by Xray: ${missing.join(', ')}.');
    }
    try {
      final config = await generateConfig(profile);
      if (!await _binding.validateConfig(config)) {
        issues.add('Xray rejected the generated configuration.');
      }
    } on FormatException catch (e) {
      issues.add(sanitizeVpnText(e.message));
    } catch (e) {
      issues.add('Validation failed: ${safeVpnError(e)}');
    }
    return issues;
  }

  @override
  Future<PVProfile> normalizeProfile(PVProfile profile) async {
    final repo = _repository;
    return repo == null ? profile : repo.resolveSecrets(profile);
  }

  @override
  Future<String> generateConfig(PVProfile profile) async {
    final apple = _binding is AppleXrayBinding;
    // Imported profiles cannot opt the device into a direct route.
    final policy = directRegion == 'off' ? 'proxyAll' : 'bypass$directRegion';
    final normalized = (await normalizeProfile(profile)).copyWith(routingPolicy: policy);
    final config = _builder.buildMap(normalized, android: Platform.isAndroid, apple: apple, userRoutes: userRoutes);
    if (Platform.isAndroid || apple) enforceEncryptedEndpoint(config);
    return jsonEncode(config);
  }

  static void enforceEncryptedEndpoint(Map<String,dynamic> config) {
    final outbound = config['outbounds'].first as Map;
    final stream = outbound['streamSettings'] as Map?;
    final settings = outbound['settings'] as Map;
    if (stream?['tlsSettings']?['allowInsecure'] == true) {
      throw const FormatException('Certificate verification is required.');
    }
    if (const {'tls','reality'}.contains(stream?['security']) || outbound['protocol']=='wireguard') return;
    if (outbound['protocol']=='shadowsocks' && const {
      'aes-128-gcm','aes-256-gcm','chacha20-ietf-poly1305','chacha20-poly1305',
      '2022-blake3-aes-128-gcm','2022-blake3-aes-256-gcm','2022-blake3-chacha20-poly1305'
    }.contains(settings['method'])) {
      return;
    }
    if (outbound['protocol']=='vmess' && const {'auto','aes-128-gcm','chacha20-poly1305'}.contains(settings['security'])) return;
    throw const FormatException('Select a profile with an encrypted connection to the VPN server.');
  }

  @override
  Future<void> start(PVProfile profile) async {
    if (_state == VpnConnectionState.connecting || _state == VpnConnectionState.connected) return;
    _lastError = null;
    ++_latencyEpoch;
    _samples.clear();
    _lastLatencyMs = null;
    _lastLatencyProbeAt = null;
    _latencyProbe = null;
    _transition(VpnConnectionState.connecting);
    try {
      final config = await generateConfig(profile);
      await _binding.start(config);
      if (!await _binding.isRunning()) {
        throw StateError('Native core did not confirm it is running.');
      }
      _startedAt = DateTime.now();
      // Stats are optional instrumentation: a failed counter reset must not
      // tear down an otherwise running VPN or create an optimistic error.
      try {
        await _binding.resetStats();
      } catch (_) {
        // A later statistics poll will report unknown counters.
      }
      _transition(VpnConnectionState.connected);
    } catch (e) {
      // Native startup may have partially established a tunnel before the
      // binding threw; always attempt cleanup before making an error visible.
      try {
        await _binding.stop();
      } catch (_) {
        // The caller must retry stop if the platform still owns a tunnel.
      }
      _startedAt = null;
      ++_latencyEpoch;
      _samples.clear();
      _lastLatencyMs = null;
      _lastLatencyProbeAt = null;
      _latencyProbe = null;
      _lastError = safeVpnError(e);
      _transition(VpnConnectionState.error, message: _lastError);
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    if (_state == VpnConnectionState.disconnected) return;
    _transition(VpnConnectionState.disconnecting);
    ++_latencyEpoch;
    _samples.clear();
    _lastLatencyMs = null;
    _lastLatencyProbeAt = null;
    _latencyProbe = null;
    try {
      await _binding.stop();
      _startedAt = null;
      _transition(VpnConnectionState.disconnected);
    } catch (e) {
      _lastError = 'Unable to stop the native VPN core.';
      _transition(VpnConnectionState.error, message: _lastError);
      rethrow;
    }
  }

  @override
  Future<void> restart(PVProfile profile) async {
    await stop();
    await start(profile);
  }

  /// Measures actual HTTPS through the active Xray outbound. This is not an
  /// unauthenticated localhost listener or a "ping" to the upstream server.
  Future<int> measureDelay() async => _binding.measureDelay(probeUrl);

  /// Traffic statistics update every 3s. Limit HTTPS probes to one each 30s
  /// and coalesce concurrent polling to conserve battery and prevent extra
  /// upstream traffic after a foreground/background transition.
  Future<int> _latencyForStatistics() async {
    final pending = _latencyProbe;
    if (pending != null) return pending;
    final last = _lastLatencyProbeAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 30)) {
      return _lastLatencyMs ?? -1;
    }
    final epoch = _latencyEpoch;
    final future = measureDelay();
    _latencyProbe = future;
    try {
      final latency = await future;
      if (epoch == _latencyEpoch) {
        _samples.record(latency);
        _lastLatencyMs = latency;
        _lastLatencyProbeAt = DateTime.now();
      }
      return epoch == _latencyEpoch ? latency : -1;
    } catch (_) {
      if (epoch == _latencyEpoch) {
        _samples.record(null);
        _lastLatencyMs = -1;
        _lastLatencyProbeAt = DateTime.now();
      }
      return -1;
    } finally {
      if (identical(_latencyProbe, future)) _latencyProbe = null;
    }
  }

  @override
  Future<bool> healthCheck() => _binding.isRunning();

  @override
  Future<VpnConnectionState> getState() async {
    final running = await _binding.isRunning();
    if (!running && _state == VpnConnectionState.connected) {
      _transition(VpnConnectionState.disconnected);
    }
    return _state;
  }

  @override
  Future<VpnCoreStatistics> getStatistics() async {
    final latency = _probesEnabled ? await _latencyForStatistics() : -1;
    return VpnCoreStatistics(
      uploadBytes: await _binding.queryUplink(),
      downloadBytes: await _binding.queryDownlink(),
      startedAt: _startedAt,
      latencyMs: latency > 0 ? latency : null,
      jitterMs: latency > 0 ? _samples.jitter : null,
    );
  }

  @override
  Future<List<String>> getLogs() async => const <String>[];

  @override
  Future<Map<String, Object?>> collectDiagnostics() async {
    final caps = await probeCapabilities();
    return <String, Object?>{
      'adapter': id,
      'binding': _binding.bindingId,
      'engineVersion': caps.version,
      'nativeAvailable': caps.protocols.isNotEmpty,
      'state': _state.name,
      'lastError': _lastError,
      'startedAt': _startedAt?.toIso8601String(),
      'lastLatencyMs': _lastLatencyMs,
      'uplinkBytes': await _binding.queryUplink(),
      'downlinkBytes': await _binding.queryDownlink(),
    };
  }

  @override
  Future<String> getVersion() async {
    if (!await _binding.isAvailable()) return 'unavailable';
    return _binding.version();
  }

  Future<void> dispose() => _events.close();
}
