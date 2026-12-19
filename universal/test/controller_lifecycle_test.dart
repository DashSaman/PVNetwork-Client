import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/vpn_core_adapter.dart';
import 'package:vpn/core/model/pv_profile.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/core/storage/secret_store.dart';

class MemoryRepository extends ProfileRepository {
  MemoryRepository() : super(secretStore: InMemorySecretStore());

  String? savedSelection;
  bool failProfileWrite = false;

  @override
  Future<void> saveSelectedProfileId(String? id) async {
    savedSelection = id;
  }

  @override
  Future<void> saveProfiles(List<PVProfile> profiles) async {
    if (failProfileWrite) throw StateError('Storage unavailable');
  }
}

class StubCore implements VpnCoreAdapter {
  StubCore(this.id);

  @override
  final String id;
  final StreamController<VpnCoreEvent> _events =
      StreamController<VpnCoreEvent>.broadcast();

  Completer<void>? startEntered;
  Completer<void>? releaseStart;
  Completer<VpnCoreStatistics>? statsResult;
  bool reportDisconnected = false;
  bool failStop = false;
  int startCalls = 0;
  int stopCalls = 0;
  VpnConnectionState state = VpnConnectionState.disconnected;

  @override
  Stream<VpnCoreEvent> get events => _events.stream;

  @override
  Future<VpnCoreCapabilities> probeCapabilities() async =>
      VpnCoreCapabilities(
        engine: id,
        protocols: const {'vless', 'wireguard'},
        features: const {'tun'},
        version: 'test',
      );

  @override
  Future<List<String>> validateProfile(PVProfile profile) async => [];

  @override
  Future<PVProfile> normalizeProfile(PVProfile profile) async => profile;

  @override
  Future<String> generateConfig(PVProfile profile) async => '{}';

  @override
  Future<void> start(PVProfile profile) async {
    startCalls++;
    state = VpnConnectionState.connecting;
    _events.add(const VpnCoreEvent(VpnConnectionState.connecting));
    final entered = startEntered;
    if (entered != null && !entered.isCompleted) entered.complete();
    await releaseStart?.future;
    state = VpnConnectionState.connected;
    _events.add(const VpnCoreEvent(VpnConnectionState.connected));
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    if (failStop) throw StateError('Native stop failed');
    state = VpnConnectionState.disconnected;
    _events.add(const VpnCoreEvent(VpnConnectionState.disconnected));
  }

  @override
  Future<void> restart(PVProfile profile) async {
    await stop();
    await start(profile);
  }

  @override
  Future<bool> healthCheck() async => state == VpnConnectionState.connected;

  @override
  Future<VpnConnectionState> getState() async =>
      reportDisconnected ? VpnConnectionState.disconnected : state;

  @override
  Future<VpnCoreStatistics> getStatistics() async =>
      statsResult == null
          ? const VpnCoreStatistics(uploadBytes: 10, downloadBytes: 20)
          : statsResult!.future;

  @override
  Future<List<String>> getLogs() async => [];

  @override
  Future<Map<String, Object?>> collectDiagnostics() async => {};

  @override
  Future<String> getVersion() async => 'test';

  void emit(VpnConnectionState next) => _events.add(VpnCoreEvent(next));

  Future<void> dispose() => _events.close();
}

PVProfile fakeProfile(String id, String engine) => PVProfile(
      id: id,
      name: id,
      protocol: engine,
      sourceType: 'manual',
      rawSource: 'vless://example',
      createdAt: DateTime.utc(2026, 10, 27),
      engineRequirements: {'engine': engine},
    );

void main() {
  test('a failed batch leaves the previous selection and secrets intact', () async {
    final repo = MemoryRepository();
    final controller = PVController(repo, primaryAdapter: StubCore('xray-core'));
    await controller.addRaw('vless://old@one.example:443?security=tls');
    final first = controller.selectedId;
    final store = repo.secrets as InMemorySecretStore;
    final before = Map.of(store.values);
    repo.failProfileWrite = true;
    await expectLater(controller.addRaw('trojan://fake@two.example:443\ntrojan://fake@three.example:443'), throwsStateError);
    expect(store.values, before);
    expect(controller.selectedId, first);
    expect(controller.profiles, hasLength(1));
    controller.dispose();
  });

  test('device capability check distinguishes unsupported imports without starting a tunnel', () async {
    final core = StubCore('xray-core');
    final controller = PVController(MemoryRepository(), primaryAdapter: core);
    await controller.addRaw('vless://a@one.example:443?security=tls\ntuic://b@two.example:443\ntrojan://c@three.example:443');
    expect(controller.hasEngine(controller.profiles.first), isNull);
    await controller.checkEngines();
    expect(controller.profiles.map(controller.hasEngine), [true, false, false]);
    expect(core.startCalls, 0);
    expect(controller.profiles.map((p) => p.id).toSet(), hasLength(3));
    controller.dispose();
  });
  test('disconnect cancels a pending start; late connected event is ignored',
      () async {
    final core = StubCore('xray-core')
      ..startEntered = Completer<void>()
      ..releaseStart = Completer<void>();
    final controller = PVController(MemoryRepository(), primaryAdapter: core);
    controller.profiles.add(fakeProfile('one', 'xray'));
    controller.selectedId = 'one';

    final connecting = controller.connect();
    await core.startEntered!.future.timeout(const Duration(seconds: 10));
    final cancelling = controller.disconnect();
    expect(controller.linkState, PVLinkState.disconnecting);

    core.releaseStart!.complete();
    await Future.wait([connecting, cancelling]);
    await Future<void>.delayed(Duration.zero);

    expect(controller.linkState, PVLinkState.disconnected);
    expect(controller.activeAdapter, isNull);
    expect(core.startCalls, 1);
    expect(core.stopCalls, 1);
    core.emit(VpnConnectionState.connected);
    await Future<void>.delayed(Duration.zero);
    expect(controller.linkState, PVLinkState.disconnected);
    controller.dispose();
    await core.dispose();
  });

  test('switching between engines stops exactly the old adapter', () async {
    final xray = StubCore('xray-core');
    final wireguard = StubCore('wireguard');
    final repo = MemoryRepository();
    final controller = PVController(repo, primaryAdapter: xray);
    controller.registry.register(wireguard);
    controller.profiles.addAll([
      fakeProfile('x', 'xray'),
      fakeProfile('w', 'wireguard'),
    ]);
    controller.selectedId = 'x';

    await controller.connect();
    expect(controller.activeAdapter, same(xray));
    await controller.switchProfile('w');
    expect(repo.savedSelection, 'w');
    expect(controller.activeAdapter, same(wireguard));
    expect(xray.stopCalls, 1);
    expect(wireguard.startCalls, 1);
    xray.emit(VpnConnectionState.error);
    await Future<void>.delayed(Duration.zero);
    expect(controller.linkState, PVLinkState.connected);

    await controller.disconnect();
    expect(wireguard.stopCalls, 1);
    expect(xray.stopCalls, 1);
    expect(controller.linkState, PVLinkState.disconnected);
    controller.dispose();
    await xray.dispose();
    await wireguard.dispose();
  });

  test('failed native stop prevents reconnect and profile switching', () async {
    final xray = StubCore('xray-core');
    final other = StubCore('wireguard');
    final controller = PVController(MemoryRepository(), primaryAdapter: xray);
    controller.registry.register(other);
    controller.profiles.addAll([
      fakeProfile('primary', 'xray'),
      fakeProfile('secondary', 'wireguard'),
    ]);
    controller.selectedId = 'primary';

    await controller.connect();
    expect(xray.startCalls, 1);
    xray.failStop = true;
    await controller.disconnect();
    expect(controller.linkState, PVLinkState.error);
    expect(controller.activeAdapter, same(xray));

    await controller.connect();
    expect(xray.startCalls, 1);
    expect(controller.lastError, contains('cleanup failed'));
    await controller.switchProfile('secondary');
    expect(controller.selectedId, 'primary');
    expect(other.startCalls, 0);

    xray.failStop = false;
    await controller.disconnect();
    expect(controller.linkState, PVLinkState.disconnected);
    await controller.switchProfile('secondary');
    expect(controller.selectedId, 'secondary');
    await controller.connect();
    expect(other.startCalls, 1);
    await controller.disconnect();
    controller.dispose();
    await xray.dispose();
    await other.dispose();
  });

  test('deleting an active profile is blocked if native stop fails',
      () async {
    final core = StubCore('xray-core');
    final controller = PVController(MemoryRepository(), primaryAdapter: core);
    controller.profiles.add(fakeProfile('primary', 'xray'));
    controller.selectedId = 'primary';

    await controller.connect();
    core.failStop = true;
    await controller.remove('primary');
    expect(controller.profiles.map((p) => p.id), contains('primary'));
    expect(controller.selectedId, 'primary');
    expect(controller.activeAdapter, same(core));

    core.failStop = false;
    await controller.remove('primary');
    expect(controller.profiles, isEmpty);
    expect(controller.selectedId, isNull);
    expect(controller.linkState, PVLinkState.disconnected);
    controller.dispose();
    await core.dispose();
  });

  test('late traffic sample does not survive disconnect', () async {
    final core = StubCore('xray-core')
      ..statsResult = Completer<VpnCoreStatistics>();
    final controller = PVController(MemoryRepository(), primaryAdapter: core);
    controller.profiles.add(fakeProfile('one', 'xray'));
    controller.selectedId = 'one';
    await controller.connect();
    final sample = controller.refreshStats();
    await controller.disconnect();
    core.statsResult!.complete(const VpnCoreStatistics(uploadBytes: 1000));
    await sample;
    expect(controller.stats, isNull);
    expect(controller.linkState, PVLinkState.disconnected);
    controller.dispose();
    await core.dispose();
  });

  test('does not assert connected if the native core reports disconnected',
      () async {
    final core = StubCore('xray-core')..reportDisconnected = true;
    final controller = PVController(MemoryRepository(), primaryAdapter: core);
    controller.profiles.add(fakeProfile('one', 'xray'));
    controller.selectedId = 'one';
    await controller.connect();
    expect(controller.linkState, PVLinkState.error);
    expect(controller.lastError, contains('did not reach'));
    expect(core.stopCalls, 1);
    controller.dispose();
    await core.dispose();
  });
}
