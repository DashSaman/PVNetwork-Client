import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../model/pv_profile.dart';
import 'session_adapter.dart';
import 'vpn_core_adapter.dart';

/// Uses the Windows connection dialog for PPP/EAP credentials. No password
/// goes in a process argument. Only the current session's entry is removed.
class WindowsRasAdapter extends SessionAdapter {
  WindowsRasAdapter(super.repository, this.askPsk);
  final Future<String?> Function() askPsk;
  static const protocols = {'sstp': 'Sstp', 'ikev2': 'Ikev2', 'l2tp-ipsec': 'L2tp'};
  static final _system = r'C:\Windows\System32';
  String? _name;
  Process? _dialog;
  @override
  String get id => 'windows-ras';
  @override
  Future<VpnCoreCapabilities> probeCapabilities() async => VpnCoreCapabilities(
    engine: id,
    protocols: Platform.isWindows && await File('$_system/rasphone.exe').exists()
        ? protocols.keys.toSet()
        : {},
    features: const {'tun'},
    version: 'Windows RAS',
  );
  @override
  Future<List<String>> validateProfile(PVProfile profile) async {
    final protocol = profile.engineRequirements['protocols'];
    if (!protocols.containsKey(protocol) ||
        !RegExp(r'^[A-Za-z0-9][A-Za-z0-9.-]{0,252}$').hasMatch(profile.endpoint ?? '')) {
      return ['Use a Windows VPN server name.'];
    }
    return [];
  }

  Future<String> _run(String script, {Map<String, String> options = const {}, String? key}) async {
    final process = await Process.start(
      '$_system/WindowsPowerShell/v1.0/powershell.exe',
      ['-NoLogo', '-NoProfile', '-NonInteractive', '-Command', r"$ErrorActionPreference='Stop'; " + script],
      environment: {'PV_RAS': _name!, ...options},
    );
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.drain<void>();
    if (key != null) process.stdin.writeln(base64.encode(utf8.encode(key)));
    await process.stdin.close();
    final code = await process.exitCode.timeout(
      const Duration(seconds: 12),
      onTimeout: () {
        process.kill();
        return -1;
      },
    );
    await errors;
    final result = (await output).trim();
    if (code != 0) throw StateError('Windows could not manage this VPN connection.');
    return result;
  }

  @override
  Future<void> launch(PVProfile profile) async {
    if ((await validateProfile(profile)).isNotEmpty) throw const FormatException('Invalid Windows endpoint.');
    final type = protocols[profile.engineRequirements['protocols']]!;
    final psk = type == 'L2tp' ? await askPsk() : null;
    if (type == 'L2tp' && (psk == null || psk.isEmpty)) throw StateError('IPsec shared key required.');
    if (cancelled) return;
    final rng = Random.secure();
    _name =
        'PVNetwork-${List.generate(12, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
    await _run(
      r'''
      $params = @{ Name=$env:PV_RAS; ServerAddress=$env:PV_SERVER; TunnelType=$env:PV_TYPE;
        EncryptionLevel='Required'; SplitTunneling=$false; RememberCredential=$false; Force=$true }
      if ($env:PV_TYPE -eq 'L2tp') {
        $params.L2tpPsk = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([Console]::ReadLine()))
      }
      Add-VpnConnection @params | Out-Null
    ''',
      options: {'PV_TYPE': type, 'PV_SERVER': profile.endpoint!},
      key: psk,
    );
    ownsSession = true;
    if (cancelled) return;
    final dialog = await Process.start('$_system/rasphone.exe', ['-d', _name!]);
    _dialog = dialog;
    dialog.stdout.drain<void>();
    dialog.stderr.drain<void>();
    dialog.exitCode.then((_) {
      if (identical(_dialog, dialog)) _dialog = null;
    });
  }

  @override
  Future<VpnConnectionState> readState() async {
    if (_name == null) return VpnConnectionState.disconnected;
    final result = await _run(r'(Get-VpnConnection -Name $env:PV_RAS).ConnectionStatus.ToString()');
    if (result == 'Connected') return VpnConnectionState.connected;
    if (_dialog != null || result == 'Connecting') return VpnConnectionState.connecting;
    if (result == 'Disconnected') return VpnConnectionState.disconnected;
    return VpnConnectionState.error;
  }

  @override
  Future<void> terminate() async {
    _dialog?.kill();
    _dialog = null;
    await _run(r'''
      $connection = Get-VpnConnection -Name $env:PV_RAS
      if ($connection.ConnectionStatus -ne 'Disconnected') {
        & "$env:SystemRoot\System32\rasdial.exe" $env:PV_RAS /disconnect | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Unable to disconnect' }
      }
      Remove-VpnConnection -Name $env:PV_RAS -Force
    ''');
    _name = null;
  }
}
