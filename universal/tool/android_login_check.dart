// Entry point for the disposable CI emulator's debug APK only.
// Production builds always use lib/main.dart. No connection leaves this test.
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:openvpn_flutter/openvpn_flutter.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/openvpn_adapter.dart';
import 'package:vpn/core/storage/profile_repository.dart';

const _fixture = '''
client
dev tun
proto tcp
remote vpn.example.invalid 1194
remote-cert-tls server
auth-user-pass
<ca>
TEST
</ca>
''';

class _LocalSession extends OpenVPN {
  VPNStage state = VPNStage.disconnected;
  @override
  bool get initialized => true;
  @override
  Future<bool> requestPermissionAndroid() async => true;
  @override
  Future<VPNStage> stage() async => state;
  @override
  Future<void> disconnect() async => state = VPNStage.disconnected;
  @override
  Future<bool> connect(
    String config,
    String name, {
    String? username,
    String? password,
    List<String>? bypassPackages,
    List<String>? allowedPackages,
    bool? certIsRequired,
    String? privateKeyPassword,
    DateTime? expireAt,
  }) async {
    if (username != 'synthetic' ||
        password != 'fixture' ||
        !config.contains('vpn.example.invalid')) {
      throw StateError('Incorrect test input');
    }
    state = VPNStage.connected;
    return true;
  }
}

Future<void> main() async {
  if (!kDebugMode || !Platform.isAndroid) return;
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  try {
    const vault = FlutterSecureStorage(
      aOptions: AndroidOptions(storageNamespace: 'pv_ci_login_check'),
    );
    final repo = ProfileRepository(storage: vault);
    final controller = PVController(repo);
    await controller.load();
    final fresh = controller.profiles.isEmpty;
    final engine = _LocalSession();
    var prompts = 0;
    controller.registry.register(
      OpenVpnAdapter(
        repo,
        (_, _) async => throw StateError('Unexpected prompt'),
        plugin: engine,
        android: true,
        loginPrompt: () async {
          prompts++;
          if (!fresh) throw StateError('Unexpected second prompt');
          return (
            credentials: (
              username: 'synthetic',
              password: 'fixture',
              keyPassword: '',
            ),
            remember: true,
          );
        },
      ),
    );
    await controller.addRaw(_fixture, source: 'file:ovpn');
    await controller.connect();
    final id = controller.selected!.id;
    if (controller.linkState != PVLinkState.connected ||
        controller.profiles.length != 1 ||
        prompts != (fresh ? 1 : 0) ||
        await repo.readOpenVpnLogin(id) == null) {
      throw StateError('Login did not survive');
    }
    await controller.disconnect();
    if (!fresh) {
      await controller.remove(id);
      if (await repo.readOpenVpnLogin(id) != null) {
        throw StateError('Login remained');
      }
    }
    controller.dispose();
    engine.dispose();
    debugPrint(
      fresh ? 'PVLoginCheck: saved' : 'PVLoginCheck: restored and removed',
    );
  } catch (_) {
    debugPrint('PVLoginCheck: failed');
  }
}
