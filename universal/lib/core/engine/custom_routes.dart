import 'dart:convert';
import 'dart:io';

/// Only locally confirmed entries become routing rules. Never deserialize raw
/// Xray expressions, outbound names, regexes or downloaded route directives.
class UserRoute {
  const UserRoute._(this.target, this.isIp, this.direct);
  final String target;
  final bool isIp;
  final bool direct;

  static UserRoute parse(String input, {required bool direct}) {
    Never invalid() => throw const FormatException('Invalid route.');
    var text = input.trim().toLowerCase();
    if (text.endsWith('.') && !text.endsWith('..')) {
      text = text.substring(0, text.length - 1);
    }
    if (text.isEmpty || text.length > 253 || text.contains('%')) invalid();
    final parts = text.split('/');
    if (parts.length > 2) invalid();
    final ip = InternetAddress.tryParse(parts.first);
    if (ip != null) {
      final bytes = ip.rawAddress;
      final bits = bytes.length * 8;
      if (parts.length == 1) return UserRoute._(ip.address, true, direct);
      final prefix = int.tryParse(parts[1]) ?? invalid();
      if (prefix < 1 || prefix > bits || prefix.toString() != parts[1]) {
        invalid();
      }
      // Reject host bits instead of silently widening a single IP to a network.
      for (var i = prefix; i < bits; i++) {
        if (bytes[i ~/ 8] & (128 >> (i % 8)) != 0) invalid();
      }
      final suffix = prefix == bits ? '' : '/$prefix';
      return UserRoute._('${ip.address}$suffix', true, direct);
    }
    final labels = text.split('.');
    if (parts.length != 1 ||
        labels.length < 2 ||
        !RegExp('[a-z]').hasMatch(labels.last) ||
        labels.any(
          (s) => !RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$').hasMatch(s),
        )) {
      invalid();
    }
    return UserRoute._(text, false, direct);
  }

  static const limit = 256;
  static String encode(List<UserRoute> rules) {
    if (rules.length > limit ||
        rules.map((r) => r.target).toSet().length != rules.length) {
      throw const FormatException('Too many or duplicate rules.');
    }
    return jsonEncode({for (final r in rules) r.target: r.direct});
  }

  static List<UserRoute> decode(String? value) {
    if (value == null) return const [];
    final data = jsonDecode(value);
    if (data is! Map<String, dynamic> || data.length > limit) {
      throw const FormatException('Invalid saved routes.');
    }
    final rules = <UserRoute>[];
    for (final entry in data.entries) {
      if (entry.value is! bool) {
        throw const FormatException('Invalid routing mode.');
      }
      final rule = parse(entry.key, direct: entry.value as bool);
      if (entry.key != rule.target) {
        throw const FormatException('Invalid saved route.');
      }
      rules.add(rule);
    }
    return List.unmodifiable(rules);
  }

  /// VPN exceptions take precedence over bypass rules. Keep IP and domain
  /// matchers in separate rules because Xray combines fields using AND.
  static Iterable<Map<String, dynamic>> compile(
    List<UserRoute> entries, {
    required bool tcpOnly,
  }) sync* {
    for (final direct in [false, true]) {
      for (final ip in [false, true]) {
        final targets = [
          for (final e in entries)
            if (e.isIp == ip && e.direct == direct)
              ip ? e.target : 'domain:${e.target}',
        ];
        if (targets.isEmpty) continue;
        yield {
          'type': 'field',
          if (ip) 'ip': targets else 'domain': targets,
          if (tcpOnly && !direct) 'network': 'tcp',
          'outboundTag': direct ? 'direct' : 'proxy',
        };
        if (tcpOnly && !direct) {
          yield {
            'type': 'field',
            if (ip) 'ip': targets else 'domain': targets,
            'network': 'udp',
            'outboundTag': 'block',
          };
        }
      }
    }
  }
}
