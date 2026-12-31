import 'dart:async';
import '../model/pv_profile.dart';
import '../storage/profile_repository.dart';
import 'vpn_core_adapter.dart';

/// Adapters with asynchronous OS-owned sessions must confirm both transitions.
/// Cancellation wakes the status loop, never races an outstanding start call.
abstract class SessionAdapter implements VpnCoreAdapter {
  SessionAdapter(this.repository);
  final ProfileRepository repository;
  final _events = StreamController<VpnCoreEvent>.broadcast();
  VpnConnectionState state = VpnConnectionState.disconnected;
  bool ownsSession = false;
  bool cancelled = false;
  DateTime? startedAt;

  @override
  Stream<VpnCoreEvent> get events => _events.stream;
  void publish(VpnConnectionState next, [String? message]) {
    if (state == next) return;
    state = next;
    _events.add(VpnCoreEvent(next, message: message));
  }

  void cancelStart() => cancelled = true;
  Future<void> launch(PVProfile profile);
  Future<void> terminate();
  Future<VpnConnectionState> readState();
  @override
  Future<PVProfile> normalizeProfile(PVProfile profile) => repository.resolveSecrets(profile);
  @override
  Future<String> generateConfig(PVProfile profile) async => (await normalizeProfile(profile)).rawSource;
  @override
  Future<void> start(PVProfile profile) async {
    if (ownsSession) throw StateError('Stop the previous tunnel first.');
    cancelled = false;
    publish(VpnConnectionState.connecting);
    await launch(await normalizeProfile(profile));
    final timer = Stopwatch()..start();
    while (!cancelled && timer.elapsed < const Duration(seconds: 45)) {
      final status = await readState().timeout(const Duration(seconds: 6));
      if (status == VpnConnectionState.connected) {
        startedAt = DateTime.now();
        publish(status);
        return;
      }
      if (status == VpnConnectionState.error ||
          (status == VpnConnectionState.disconnected && timer.elapsed.inSeconds >= 3)) {
        throw StateError('The VPN did not connect. Check the server and credentials.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    if (!cancelled) throw TimeoutException('VPN handshake timed out.');
  }

  @override
  Future<void> stop() async {
    if (ownsSession) {
      publish(VpnConnectionState.disconnecting);
      await terminate().timeout(const Duration(seconds: 16));
      final timer = Stopwatch()..start();
      while (await readState().timeout(const Duration(seconds: 6)) != VpnConnectionState.disconnected) {
        if (timer.elapsed.inSeconds >= 10) throw StateError('VPN stop was not confirmed.');
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
    ownsSession = false;
    startedAt = null;
    publish(VpnConnectionState.disconnected);
  }

  @override
  Future<void> restart(PVProfile profile) async {
    await stop();
    await start(profile);
  }

  @override
  Future<VpnConnectionState> getState() async => ownsSession ? readState() : state;
  @override
  Future<bool> healthCheck() async => await getState() == VpnConnectionState.connected;
  @override
  Future<VpnCoreStatistics> getStatistics() async => VpnCoreStatistics(startedAt: startedAt);
  @override
  Future<List<String>> getLogs() async => const [];
  @override
  Future<Map<String, Object?>> collectDiagnostics() async => {'engine': id, 'state': state.name};
  @override
  Future<String> getVersion() async => (await probeCapabilities()).version;
}
