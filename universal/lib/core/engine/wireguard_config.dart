import 'dart:convert';
import 'dart:io';

/// A bounded, single-peer full-tunnel subset of wg-quick. Never execute hooks
/// or silently discard route, resolver or peer settings.
class WireGuardConfig {
  WireGuardConfig(this.settings, this.resolver);
  final Map<String, dynamic> settings;
  final String? resolver;

  static Never _invalid() => throw const FormatException(
    'Use a single-peer WireGuard profile with an IPv4 default route, inline keys and at most one IPv4 DNS server.',
  );

  static String _key(String? value) {
    if (value == null || !RegExp(r'^[A-Za-z0-9+/]{43}=$').hasMatch(value)) _invalid();
    final bytes = base64.decode(value);
    if (bytes.length != 32 || bytes.every((b) => b == 0) || base64.encode(bytes) != value) _invalid();
    return value;
  }

  static int _number(String? text, int min, int max) {
    final n = int.tryParse(text ?? '', radix: 10);
    if (n == null || n < min || n > max) _invalid();
    return n;
  }

  static WireGuardConfig parse(String text) {
    final local = <String, String>{};
    final peer = <String, String>{};
    Map<String, String>? section;
    for (final raw in const LineSplitter().convert(text.trim())) {
      final line = raw.split('#').first.trim();
      if (line.isEmpty) continue;
      if (line.toLowerCase() == '[interface]' && section == null) {
        section = local;
        continue;
      }
      if (line.toLowerCase() == '[peer]' && identical(section, local)) {
        section = peer;
        continue;
      }
      final eq = line.indexOf('=');
      if (section == null || eq <= 0) _invalid();
      final name = line.substring(0, eq).trim().toLowerCase();
      final value = line.substring(eq + 1).trim();
      final permitted = identical(section, local)
          ? const {'privatekey', 'address', 'dns', 'mtu'}
          : const {'publickey', 'presharedkey', 'allowedips', 'endpoint', 'persistentkeepalive'};
      if (!permitted.contains(name) || section.containsKey(name) || value.isEmpty) _invalid();
      section[name] = value;
    }
    final addresses = (local['address'] ?? '').split(',').map((v) => v.trim()).toList();
    final families = <InternetAddressType>{};
    for (final cidr in addresses) {
      final parts = cidr.split('/');
      final ip = InternetAddress.tryParse(parts.first);
      if (parts.length != 2 || ip == null || !families.add(ip.type)) _invalid();
      _number(parts.last, 0, ip.type == InternetAddressType.IPv4 ? 32 : 128);
    }
    final routes = (peer['allowedips'] ?? '').split(',').map((v) => v.trim()).toList();
    if (!families.contains(InternetAddressType.IPv4) ||
        !routes.contains('0.0.0.0/0') ||
        routes.any((r) => r != '0.0.0.0/0' && r != '::/0') ||
        (routes.contains('::/0') && !families.contains(InternetAddressType.IPv6))) {
      _invalid();
    }
    final resolver = local['dns'];
    if (resolver != null && InternetAddress.tryParse(resolver)?.type != InternetAddressType.IPv4) _invalid();
    final endpoint = peer['endpoint'] ?? '';
    final match = RegExp(r'^([a-zA-Z0-9.-]+|\[[0-9a-fA-F:]+\]):(\d{1,5})$').firstMatch(endpoint);
    if (match == null) _invalid();
    _number(match.group(2), 1, 65535);
    if (endpoint.startsWith('[') &&
        InternetAddress.tryParse(endpoint.substring(1, endpoint.indexOf(']'))) == null) {
      _invalid();
    }
    return WireGuardConfig({
      'secretKey': _key(local['privatekey']),
      'address': addresses,
      'mtu': _number(local['mtu'] ?? '1420', 576, 65535),
      'noKernelTun': true,
      'domainStrategy': routes.contains('::/0') ? 'ForceIPv4v6' : 'ForceIPv4',
      'peers': [
        {
          'publicKey': _key(peer['publickey']),
          if (peer.containsKey('presharedkey')) 'preSharedKey': _key(peer['presharedkey']),
          'allowedIPs': routes,
          'endpoint': endpoint,
          'keepAlive': _number(peer['persistentkeepalive'] ?? '0', 0, 65535),
        },
      ],
    }, resolver);
  }
}
