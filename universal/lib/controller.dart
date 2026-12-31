import 'dart:async';

import 'package:flutter/foundation.dart';

import 'core/engine/vpn_core_adapter.dart';
import 'core/engine/custom_routes.dart';
import 'core/engine/quality.dart';
import 'core/engine/openvpn_adapter.dart';
import 'core/engine/session_adapter.dart';
import 'core/engine/xray_adapter.dart';
import 'core/import/profile_detector.dart';
import 'core/model/pv_profile.dart';
import 'core/security/safe_error.dart';
import 'core/storage/profile_repository.dart';

enum PVLinkState { disconnected, connecting, connected, disconnecting, error }

class EngineRegistry {
  final Map<String, VpnCoreAdapter> _adapters = <String, VpnCoreAdapter>{};

  void register(VpnCoreAdapter adapter) => _adapters[adapter.id] = adapter;
  VpnCoreAdapter? operator [](String id) => _adapters[id];

  VpnCoreAdapter? forProfile(PVProfile profile) {
    if (profile.subscriptionUrl != null || profile.sourceType == 'subscription' ||
        profile.protocol == 'sing-box / Xray JSON') {
      return null;
    }
    final required = profile.engineRequirements['engine'];
    if (const {'sstp','l2tp-ipsec'}.contains(profile.engineRequirements['protocols']) &&
        required == 'windows-ras' && _adapters.containsKey('packet-ppp')) {
      return _adapters['packet-ppp'];
    }
    if (profile.protocol == 'IKEV2' && profile.engineRequirements['protocols'] == 'ikev2' &&
        _adapters.containsKey('system-ikev2')) {
      return _adapters['system-ikev2'];
    }
    if (profile.protocol == 'WireGuard' && required == 'wireguard' && profile.sourceType == 'file:conf') {
      return _adapters['xray-core'];
    }
    final canonical = switch (required) {
      null || '' || 'generic' || 'xray' || 'xray-json' => 'xray-core',
      final other => other,
    };
    return _adapters[canonical];
  }

  List<VpnCoreAdapter> get all => List.unmodifiable(_adapters.values);
}

/// Serializes native VPN lifecycle operations. Cancellation invalidates the
/// pending connection request immediately, but waits for an in-flight native
/// start to settle before stopping it; a stop must not race a late start.
/// Native start timeouts and hard process recovery are separate device gates.
class PVController extends ChangeNotifier {
  PVController(this.repository, {VpnCoreAdapter? primaryAdapter})
      : registry = EngineRegistry() {
    final adapter = primaryAdapter ?? XrayAdapter(repository: repository);
    registry.register(adapter);
    _defaultAdapter = adapter;
  }

  final ProfileRepository repository;
  List<UserRoute> _routes = const [];
  List<UserRoute> get routes => _routes;
  void _applyRoutes(List<UserRoute> entries) {
    _routes = List.unmodifiable(entries);
    final core = registry['xray-core'];
    if (core is XrayAdapter) core.userRoutes = _routes;
    _notify();
  }
  Future<void> saveRoutes(List<UserRoute> entries) {
    final copy = List<UserRoute>.unmodifiable(entries);
    return _serialize(() async {
      await repository.saveRoutes(copy);
      _applyRoutes(copy);
    });
  }
  final preferences = ValueNotifier<({String theme, String language, bool probes, String region})>(
    (theme: 'light', language: 'system', probes: false, region: 'off'),
  );
  Future<void> updatePreferences({String? theme, String? language, bool? probes, String? region}) async {
    if (theme != null) await repository.saveTheme(theme);
    if (language != null) await repository.saveLanguage(language);
    if (probes != null) await repository.saveProbes(probes);
    if (region != null) await repository.saveRegion(region);
    final old = preferences.value;
    _applyPreferences(theme ?? old.theme, language ?? old.language, probes ?? old.probes, region ?? old.region);
  }

  void _applyPreferences(String? theme, String? language, bool probes, String? region) {
    final direct = const {'IR','CN','IQ','RU'}.contains(region) ? region! : 'off';
    final core = registry['xray-core'];
    if (core is XrayAdapter) {
      core.probesEnabled = probes;
      core.directRegion = direct;
    }
    preferences.value = (
      theme: const {'light','dark','system'}.contains(theme) ? theme! : 'light',
      language: const {'fa','en','ar','ru','zh','de','tr','ja','system'}.contains(language) ? language! : 'system',
      region: direct,
      probes: probes,
    );
    if (!probes) stats = null;
    _notify();
  }
  final EngineRegistry registry;
  late final VpnCoreAdapter _defaultAdapter;
  VpnCoreAdapter? _activeAdapter;
  StreamSubscription<VpnCoreEvent>? _adapterSubscription;
  Timer? _statsTimer;
  Future<void> _operationTail = Future<void>.value();
  int _intentGeneration = 0;
  bool _disposed = false;

  final List<PVProfile> profiles = <PVProfile>[];
  String? selectedId;
  PVLinkState linkState = PVLinkState.disconnected;
  String? lastError;
  OpenVpnIssue? openVpnIssue;
  VpnCoreStatistics? stats;
  final _quality = QualityWindow();
  DeviceHttpsProbe? _deviceProbe;
  bool _measuring = false;
  bool get measuring => _measuring;
  int? get pingMs => _quality.hasResult ? _quality.ping : stats?.latencyMs;
  int? get jitterMs => _quality.hasResult ? _quality.jitter : stats?.jitterMs;
  bool get qualityFailed => !_measuring && _quality.hasResult && _quality.ping == null;
  void _clearQuality() {
    _deviceProbe?.close();
    _deviceProbe = null;
    _measuring = false;
    _quality.clear();
  }

  Future<void> checkQuality() async {
    final session = _activeAdapter;
    final generation = _intentGeneration;
    if (_measuring || session == null || linkState != PVLinkState.connected) return;
    bool valid() => _current(generation) && identical(_activeAdapter, session) &&
        linkState == PVLinkState.connected;
    _quality.clear();
    _measuring = true;
    final probe = session is XrayAdapter ? null : DeviceHttpsProbe();
    _deviceProbe = probe;
    _notify();
    try {
      for (var i = 0; i < 4 && valid(); i++) {
        int? result;
        try {
          if (!await session.healthCheck() || !valid()) return;
          result = await (session is XrayAdapter ? session.measureDelay() : probe!.sample())
              .timeout(const Duration(seconds: 9));
        } catch (_) {
          // Keep the VPN running if the measurement endpoint is unavailable.
        }
        if (!valid()) return;
        _quality.record(result);
        _notify();
        if (i != 3) await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    } finally {
      probe?.close();
      if (identical(probe, _deviceProbe)) _deviceProbe = null;
      if (_current(generation)) {
        _measuring = false;
        _notify();
      }
    }
  }

  PVProfile? get selected {
    for (final profile in profiles) {
      if (profile.id == selectedId) return profile;
    }
    return null;
  }

  /// Backwards compatible primary adapter; the live session may use another.
  VpnCoreAdapter? get adapter => _activeAdapter ?? _defaultAdapter;
  VpnCoreAdapter? get activeAdapter => _activeAdapter;

  bool get isBusy => linkState == PVLinkState.connecting ||
      linkState == PVLinkState.disconnecting;

  VpnCoreAdapter? adapterFor(PVProfile? profile) =>
      profile == null ? null : registry.forProfile(profile);

  final Map<String, Set<String>> _available = {};
  List<String> protocolsFor(String id) => (_available[id] ?? const <String>{}).toList()..sort();
  /// Null while the OS capability check is pending. This says nothing about
  /// the validity or reachability of a particular server.
  bool? hasEngine(PVProfile profile) {
    final chosen = adapterFor(profile);
    if (chosen == null) return false;
    final available = _available[chosen.id];
    if (available == null) return null;
    final required = profile.engineRequirements['protocols'];
    return available.isNotEmpty &&
        (required == null || required.split(',').every((p) => available.contains(p.trim())));
  }

  Future<void> checkEngines() async {
    await Future.wait(registry.all.map((adapter) async {
      try {
        final caps = await adapter.probeCapabilities().timeout(const Duration(seconds: 10));
        _available[adapter.id] = caps.protocols;
      } catch (_) {
        _available[adapter.id] = {};
      }
    }));
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _serialize(Future<void> Function() task) {
    final result = _operationTail.then((_) => task());
    // A failed operation must not poison the queue of future operations.
    _operationTail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  bool _current(int generation) =>
      !_disposed && generation == _intentGeneration;

  Future<void> _listenTo(VpnCoreAdapter adapter, int generation) async {
    await _adapterSubscription?.cancel();
    _adapterSubscription = adapter.events.listen((event) {
      if (!_current(generation) || !identical(_activeAdapter, adapter)) return;
      // A start callback may report connected before external reachability
      // checks. This only describes core state, not data-path certification.
      linkState = switch (event.state) {
        VpnConnectionState.connected => PVLinkState.connected,
        VpnConnectionState.disconnected => PVLinkState.disconnected,
        VpnConnectionState.disconnecting => PVLinkState.disconnecting,
        VpnConnectionState.error => PVLinkState.error,
        _ => PVLinkState.connecting,
      };
      if (event.message != null) lastError = event.message;
      _notify();
    });
  }

  Future<void> load() async {
    _applyRoutes(await repository.loadRoutes());
    _applyPreferences(await repository.loadTheme(), await repository.loadLanguage(), await repository.loadProbes(), await repository.loadRegion());
    final loaded = await repository.loadProfiles();
    profiles
      ..clear()
      ..addAll(loaded);
    selectedId = await repository.loadSelectedProfileId();
    if (selected == null && profiles.isNotEmpty) selectedId = profiles.first.id;
    _notify();
  }

  Future<void> addRaw(String value, {String source = 'text'}) => _serialize(() async {
    final imported = detector.detectMany(value, sourceType: source);
    final file = source == 'file:ovpn' && imported.length == 1 &&
        imported.single.engineRequirements['engine'] == 'openvpn';
    // Keep the same profile ID (and its bound secure login) when the same
    // file is opened twice. Never match by display name or server alone.
    if (file) {
      String normalized(String data) => data.replaceAll('\r\n', '\n').trim();
      final incoming = imported.single;
      for (final previous in profiles) {
        if (previous.engineRequirements['engine'] != 'openvpn' ||
            previous.endpoint != incoming.endpoint || previous.sourceType == 'pvnetwork') {
          continue;
        }
        final original = await repository.resolveSecrets(previous);
        if (normalized(original.rawSource) != normalized(incoming.rawSource)) continue;
        if (_activeAdapter == null && !isBusy) {
          await select(previous.id);
          clearError();
        }
        return;
      }
    }
    final pending = <PVProfile>[];
    final batch = <PVProfile>[];
    try {
      for (final item in imported) {
        final profile = item.toProfile();
        pending.add(profile);
        batch.add(await repository.secureImportedProfile(profile));
      }
      await repository.saveProfiles([...batch, ...profiles]);
    } catch (_) {
      for (final profile in pending) {
        try {
          await repository.secrets.deletePrefix('${profile.id}.');
        } catch (_) {
          // Keep the original write error. Do not remove any previous import.
        }
      }
      rethrow;
    }
    profiles.insertAll(0, batch);
    if (selectedId == null || (file && _activeAdapter == null && !isBusy)) {
      selectedId = batch.first.id;
      if (file && linkState == PVLinkState.error) {
        lastError = null;
        linkState = PVLinkState.disconnected;
      }
      // The list is durable. A missing selection falls back to its first item.
      try { await repository.saveSelectedProfileId(selectedId); } catch (_) {}
    }
    _notify();
  });

  /// Restore and redelivery are idempotent. Access is granted by the gateway,
  /// never by the client-side transaction status alone.
  Future<void> deliverProfile(String value) async {
    final items = detector.detectMany(value, sourceType: 'pvnetwork');
    if (items.length != 1 || items.single.subscriptionUrl != null) {
      throw StateError('Expected one service profile.');
    }
    final incoming = items.single.toProfile();
    final target = adapterFor(incoming);
    if (target == null || (await target.probeCapabilities()).protocols.isEmpty ||
        (await target.validateProfile(incoming)).isNotEmpty) {
      throw StateError('The delivered profile cannot run on this device.');
    }
    for (final p in profiles.where((p) => p.sourceType == 'pvnetwork')) {
      if ((await repository.resolveSecrets(p)).rawSource == incoming.rawSource) {
        await persist();
        return;
      }
    }
    await addRaw(value, source: 'pvnetwork');
  }

  Future<void> select(String id) async {
    if (!profiles.any((p) => p.id == id)) return;
    if (selectedId != id && _activeAdapter == null) {
      openVpnIssue = null;
      lastError = null;
      if (linkState == PVLinkState.error) linkState = PVLinkState.disconnected;
    }
    selectedId = id;
    await repository.saveSelectedProfileId(id);
    _notify();
  }

  Future<void> switchProfile(String id) async {
    if (!profiles.any((p) => p.id == id) || id == selectedId) return;
    final shouldReconnect = linkState == PVLinkState.connected ||
        linkState == PVLinkState.connecting;
    if (_activeAdapter != null &&
        (shouldReconnect || linkState == PVLinkState.error)) {
      await disconnect();
    }
    // Never change the displayed selected node while the old tunnel still
    // owns native resources after a failed stop.
    if (_activeAdapter != null || linkState == PVLinkState.disconnecting) {
      return;
    }
    await select(id);
    if (shouldReconnect) await connect();
  }

  Future<void> remove(String id) async {
    if (selectedId == id &&
        (_activeAdapter != null || linkState != PVLinkState.disconnected)) {
      await disconnect();
      if (_activeAdapter != null || linkState != PVLinkState.disconnected) {
        // Keep the profile and its secrets while a failing native session
        // might still rely on them. The user can retry disconnect first.
        return;
      }
    }
    final target = profiles.where((p) => p.id == id).firstOrNull;
    profiles.removeWhere((p) => p.id == id);
    if (selectedId == id) {
      selectedId = profiles.isEmpty ? null : profiles.first.id;
    }
    // Avoid deleting secrets before the new selection is durable.
    await persist();
    if (target != null) {
      try {
        await repository.deleteProfileSecrets(target);
      } catch (_) {
        // Do not leave a removed profile active if the secret backend fails;
        // operator diagnostics can collect an explicit cleanup warning later.
      }
    }
  }

  Future<void> connect() {
    final profile = selected;
    if (profile == null || isBusy || linkState == PVLinkState.connected) {
      return Future<void>.value();
    }
    if (_activeAdapter != null) {
      lastError = 'A previous VPN session is still active or its cleanup failed. Disconnect it before starting another.';
      linkState = PVLinkState.error;
      _notify();
      return Future<void>.value();
    }
    final chosen = adapterFor(profile);
    if (chosen == null) {
      lastError = sanitizeVpnText('No enabled engine for "${profile.engineRequirements['engine'] ?? profile.protocol}".');
      linkState = PVLinkState.error;
      _notify();
      return Future<void>.value();
    }

    final generation = ++_intentGeneration;
    _activeAdapter = chosen;
    openVpnIssue = null;
    _clearQuality();
    lastError = null;
    stats = null;
    linkState = PVLinkState.connecting;
    _notify();

    return _serialize(() async {
      try {
        if (!_current(generation)) return;
        await _listenTo(chosen, generation);
        if (!_current(generation)) return;
        final caps = await chosen.probeCapabilities();
        if (!_current(generation)) return;
        if (caps.protocols.isEmpty) {
          throw StateError('The ${caps.engine} is not available on this platform.');
        }
        final issues = await chosen.validateProfile(profile);
        if (!_current(generation)) return;
        if (issues.isNotEmpty) throw StateError(issues.join(' '));

        await chosen.start(profile);
        if (_current(generation) && chosen is OpenVpnSession) openVpnIssue = chosen.issue;
        // Cancelling while native start is running invalidates its events.
        // The queued disconnect will now stop this exact adapter.
        if (!_current(generation)) return;
        // A returned start is not a proof of Internet connectivity.
        final state = await chosen.getState();
        if (!_current(generation)) return;
        if (state != VpnConnectionState.connected) {
          throw StateError('Native engine did not reach the connected state.');
        }
        linkState = PVLinkState.connected;
        _notify();
        _statsTimer?.cancel();
        _statsTimer = Timer.periodic(const Duration(seconds: 3), (_) {
          unawaited(refreshStats());
        });
      } catch (e) {
        if (!_current(generation)) return;
        if (chosen is OpenVpnSession) openVpnIssue = chosen.issue;
        lastError = safeVpnError(e);
        linkState = PVLinkState.error;
        _notify();
        await _adapterSubscription?.cancel();
        _adapterSubscription = null;
        try {
          await chosen.stop();
          _activeAdapter = null;
        } catch (_) {
          // Retain the active adapter so the user can retry a failed stop.
        }
        linkState = PVLinkState.error;
        _notify();
      }
    });
  }

  Future<void> disconnect() {
    if (linkState == PVLinkState.disconnected && _activeAdapter == null) {
      return Future<void>.value();
    }
    final pending = _activeAdapter;
    if (pending is SessionAdapter) pending.cancelStart();
    if (pending is XrayAdapter) pending.cancelStart();
    final generation = ++_intentGeneration;
    _statsTimer?.cancel();
    _statsTimer = null;
    stats = null;
    _clearQuality();
    linkState = PVLinkState.disconnecting;
    _notify();
    return _serialize(() async {
      final session = _activeAdapter;
      String? stopError;
      try {
        if (session != null) await session.stop();
      } catch (e) {
        stopError = safeVpnError(e);
      } finally {
        if (_current(generation)) {
          await _adapterSubscription?.cancel();
          _adapterSubscription = null;
          if (stopError == null) _activeAdapter = null;
          lastError = stopError;
          linkState = stopError == null ? PVLinkState.disconnected : PVLinkState.error;
          _notify();
        }
      }
    });
  }

  Future<void> toggle() =>
      linkState == PVLinkState.connected || linkState == PVLinkState.connecting
          ? disconnect()
          : connect();

  Future<void> refreshStats() async {
    final session = _activeAdapter;
    final generation = _intentGeneration;
    if (linkState != PVLinkState.connected || session == null) return;
    try {
      if (!await session.healthCheck()) {
        if (_current(generation) && identical(_activeAdapter, session)) {
          await disconnect();
          if (_activeAdapter == null && _intentGeneration == generation + 1) {
            lastError = 'The tunnel closed. Check the connection before retrying.';
            linkState = PVLinkState.error;
            _notify();
          }
        }
        return;
      }
      if (!_current(generation)) return;
      final newStats = await session.getStatistics();
      if (_current(generation) &&
          identical(_activeAdapter, session) &&
          linkState == PVLinkState.connected) {
        stats = newStats;
        _notify();
      }
    } catch (_) {
      // Diagnostic polling failures must not flip tunnel state.
    }
  }

  void clearError() {
    openVpnIssue = null;
    lastError = null;
    if (linkState == PVLinkState.error && _activeAdapter == null) {
      linkState = PVLinkState.disconnected;
    }
    _notify();
  }

  Future<void> persist() async {
    await repository.saveProfiles(profiles);
    await repository.saveSelectedProfileId(selectedId);
    _notify();
  }

  @override
  void dispose() {
    _clearQuality();
    _disposed = true;
    preferences.dispose();
    ++_intentGeneration;
    _statsTimer?.cancel();
    final subscription = _adapterSubscription;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }

  static final ProfileDetector detector = ProfileDetector();
}
