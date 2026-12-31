import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'xray_mobile_binding.dart';

/// Package-local helper with inherited pipes. No management listener,
/// config files, shell expansion or command-line credentials.
class WindowsXrayBinding implements XrayMobileBinding {
  WindowsXrayBinding({Directory? directory})
    : directory = directory ?? File(Platform.resolvedExecutable).parent;
  final Directory directory;
  Process? _process;
  StreamIterator<String>? _responses;
  Future<void> _tail = Future.value();
  @override
  String get bindingId => 'pvwin';
  @override
  Future<bool> isAvailable() async =>
      Platform.isWindows &&
      await File('${directory.path}/pvwin.exe').exists() &&
      await File('${directory.path}/wintun.dll').exists();

  static String windowsConfig(String raw) {
    final config = jsonDecode(raw) as Map<String, dynamic>;
    final inbound = (config['inbounds'] as List).single as Map;
    if (inbound['protocol'] != 'tun') throw const FormatException('Expected one TUN interface.');
    final settings = inbound['settings'] as Map<String, dynamic>;
    settings.addAll(<String, dynamic>{
      'desc': 'PVNetwork',
      'gateway': ['198.18.0.1/30', 'fd42:7076:6e65::1/126'],
      'dns': ['198.18.0.2'],
      'autoSystemRoutingTable': ['0.0.0.0/1', '128.0.0.0/1', '::/1', '8000::/1'],
      'autoOutboundsInterface': 'auto',
    });
    config['log'] = {'loglevel': 'none'};
    return jsonEncode(config);
  }

  Future<T> _send<T>(String action, [String? config]) {
    final result = _tail.then((_) async {
      if (_process == null) {
        if (!{'version', 'validate', 'start'}.contains(action)) throw StateError('Windows engine is closed.');
        if (!await isAvailable()) throw StateError('Windows engine is missing.');
        final process = await Process.start(
          '${directory.path}/pvwin.exe',
          const [],
          workingDirectory: directory.path,
        );
        _process = process;
        process.stderr.drain<void>();
        _responses = StreamIterator(
          process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .where((line) => line.startsWith('PV1 ')),
        );
      }
      final process = _process!;
      final responses = _responses!;
      try {
        process.stdin.writeln(
          jsonEncode({'Action': action, if (config != null) 'Config': windowsConfig(config)}),
        );
        await process.stdin.flush();
        if (!await responses.moveNext().timeout(const Duration(seconds: 25))) {
          throw StateError('Engine stopped.');
        }
        final value = jsonDecode(responses.current.substring(4)) as T;
        if (action == 'stop') {
          await process.stdin.close();
          await process.exitCode.timeout(const Duration(seconds: 8));
          _process = null;
          _responses = null;
        }
        return value;
      } catch (_) {
        // EOF asks the helper to close Xray and remove its owned routes.
        await process.stdin.close().catchError((_) {});
        try {
          await process.exitCode.timeout(const Duration(seconds: 8));
        } on TimeoutException {
          throw StateError('Check the Windows VPN adapter before retrying.');
        }
        _process = null;
        _responses = null;
        throw StateError('Windows tunnel failed. Check Wintun and administrative permissions.');
      }
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  @override
  Future<bool> prepare() => isAvailable();
  @override
  Future<String> version() => _send<String>('version');
  @override
  Future<bool> validateConfig(String config) => _send<bool>('validate', config);
  @override
  Future<void> start(String config, {int tunFd = -1}) async {
    if (!await _send<bool>('start', config)) {
      throw StateError('Wintun could not start. Verify Windows administrator access.');
    }
  }

  @override
  Future<void> stop() async {
    if (_process != null && !await _send<bool>('stop')) throw StateError('Windows tunnel cleanup failed.');
  }

  @override
  Future<bool> isRunning() async => _process != null && await _send<bool>('state');
  @override
  Future<int> queryUplink() => _send<int>('up');
  @override
  Future<int> queryDownlink() => _send<int>('down');
  @override
  Future<void> resetStats() async {
    await _send<bool>('reset');
  }

  @override
  Future<int> measureDelay(String url) => _send<int>('delay');
  @override
  Future<void> initEnvironment(String assetLocation, String configLocation) async {}
}
