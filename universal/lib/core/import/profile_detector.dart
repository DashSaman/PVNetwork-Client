import 'dart:convert';
import 'dart:math';

import '../engine/wireguard_config.dart';
import '../model/pv_profile.dart';

class ProfileDetectionResult {
  const ProfileDetectionResult({
    required this.protocol,
    required this.name,
    required this.sourceType,
    required this.rawSource,
    this.endpoint,
    this.subscriptionUrl,
    this.metadata = const <String, String>{},
    this.unsupportedFields = const <String>[],
    this.transport,
    this.security,
    this.dnsPolicy,
    this.routingPolicy,
    this.engineRequirements = const <String, String>{},
    this.secretRefs = const <String, String>{},
  });

  final String protocol;
  final String name;
  final String sourceType;
  final String rawSource;
  final String? endpoint;
  final String? subscriptionUrl;
  final Map<String, String> metadata;
  final List<String> unsupportedFields;
  final String? transport;
  final String? security;
  final String? dnsPolicy;
  final String? routingPolicy;
  final Map<String, String> engineRequirements;
  final Map<String, String> secretRefs;

  static final _random = Random.secure();
  PVProfile toProfile() => PVProfile(
        id: base64Url.encode(List.generate(18, (_) => _random.nextInt(256))),
        name: name,
        protocol: protocol,
        sourceType: sourceType,
        rawSource: rawSource,
        createdAt: DateTime.now(),
        endpoint: endpoint,
        subscriptionUrl: subscriptionUrl,
        metadata: metadata,
        unsupportedFields: unsupportedFields,
        transport: transport,
        security: security,
        dnsPolicy: dnsPolicy,
        routingPolicy: routingPolicy,
        engineRequirements: engineRequirements,
        secretRefs: secretRefs,
      );
}

class ProfileDetector {
  static const Set<String> supportedSchemes = <String>{
    'vless',
    'vmess',
    'trojan',
    'ss',
    'hysteria',
    'hysteria2',
    'hy2',
    'tuic',
    'socks',
    'socks5',
    'socks5s',
    'socks5+tls',
    'https-proxy',
    'wg',
    'http',
    'https',
    'wireguard',
    'sstp',
    'l2tp',
    'l2tp-ipsec',
    'ikev2',
  };

  /// Schemes the first-party Xray core can serve today.
  static const Set<String> _xraySchemes = <String>{'vless', 'vmess', 'trojan', 'ss', 'socks', 'socks5','hysteria2','hy2','socks5s','socks5+tls','https-proxy'};

  List<ProfileDetectionResult> detectMany(String input, {String sourceType = 'text'}) {
    var raw = input.trim();
    if (raw.length > 2 * 1024 * 1024) throw const FormatException('Profile is too large.');
    if (!raw.contains('://') && RegExp(r'^[a-zA-Z0-9+/_=\s-]+$').hasMatch(raw)) {
      try {
        final content = utf8.decode(base64.decode(base64.normalize(raw.replaceAll(RegExp(r'\s+'), ''))));
        if (content.contains('://') || _looksLikeWireGuard(content) || _looksLikeOpenVpn(content)) {
          raw = content.trim();
        }
      } on FormatException {
        // Fall through to the regular format check.
      }
    }
    final lines = const LineSplitter().convert(raw).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (lines.length > 1 && RegExp(r'^[A-Za-z0-9+-]+://').hasMatch(lines.first)) {
      if (lines.length > 256) throw const FormatException('Too many servers.');
      return lines.map((line) => detect(line, sourceType: sourceType)).toList();
    }
    return [detect(raw, sourceType: sourceType)];
  }

  ProfileDetectionResult detect(String input, {String sourceType = 'text'}) {
    final raw = input.trim();
    if (raw.isEmpty) throw const FormatException('Configuration is empty.');

    if (_looksLikeWireGuard(raw)) return _wireGuard(raw, sourceType);
    if (_looksLikeOpenVpn(raw)) return _openVpn(raw, sourceType);
    if (_looksLikeJson(raw)) return _json(raw, sourceType);
    if (_looksLikeClashYaml(raw)) return _clash(raw, sourceType);

    final firstLine = raw.split(RegExp(r'\s+')).first;
    final uri = Uri.tryParse(firstLine);
    if (uri != null && supportedSchemes.contains(uri.scheme.toLowerCase())) {
      if (uri.scheme == 'wireguard' || uri.scheme == 'wg') {
        if (raw != firstLine) throw const FormatException('Invalid WireGuard link.');
        return _wireGuardLink(uri, sourceType);
      }
      if (uri.scheme.toLowerCase() == 'vmess') return _vmess(firstLine, sourceType);
      if (const {'sstp', 'ikev2', 'l2tp-ipsec', 'l2tp'}.contains(uri.scheme)) {
        if (uri.userInfo.isNotEmpty || uri.hasPort || uri.hasQuery || uri.hasFragment ||
            uri.path.isNotEmpty || !RegExp(r'^[a-zA-Z0-9.-]+$').hasMatch(uri.host) || raw != firstLine) {
          throw const FormatException('Use a server name without credentials.');
        }
        final mode = uri.scheme == 'l2tp' ? 'l2tp-ipsec' : uri.scheme;
        return ProfileDetectionResult(
          protocol: mode.toUpperCase(), name: uri.host, sourceType: sourceType,
          rawSource: raw, endpoint: uri.host,
          engineRequirements: {'engine': 'windows-ras', 'protocols': mode},
        );
      }
      if (uri.scheme == 'http' || uri.scheme == 'https') {
        if (uri.host.isEmpty) throw const FormatException('A subscription host is required.');
        return ProfileDetectionResult(
          protocol: 'Subscription',
          name: uri.host.isEmpty ? 'Subscription' : uri.host,
          sourceType: 'subscription',
          rawSource: raw,
          endpoint: uri.host,
          subscriptionUrl: firstLine,
          engineRequirements: const {'engine': 'subscription'},
        );
      }
      return _uri(firstLine, sourceType);
    }

    final lines = raw.split(RegExp(r'[\r\n]+')).where((String line) => line.trim().isNotEmpty).toList();
    if (lines.length > 1 && lines.any((String line) {
      final parsed = Uri.tryParse(line.trim());
      return parsed != null && supportedSchemes.contains(parsed.scheme.toLowerCase());
    })) {
      return ProfileDetectionResult(
        protocol: 'Subscription bundle',
        name: 'Imported bundle',
        sourceType: 'bundle',
        rawSource: raw,
        metadata: <String, String>{'entries': lines.length.toString()},
      );
    }

    throw const FormatException('PVNetwork could not identify this configuration format.');
  }

  bool _looksLikeOpenVpn(String raw) {
    final l = raw.toLowerCase();
    return RegExp(r'^[ \t]*(client|tls-client)(?:[ \t#;]|\r?$)', multiLine: true).hasMatch(l) &&
        RegExp(r'^[ \t]*remote[ \t]+', multiLine: true).hasMatch(l);
  }

  bool _looksLikeWireGuard(String raw) {
    final l = raw.toLowerCase();
    return l.contains('[interface]') && l.contains('[peer]') &&
        (l.contains('privatekey') || l.contains('publickey'));
  }

  bool _looksLikeJson(String raw) => raw.startsWith('{') && raw.endsWith('}');

  bool _looksLikeClashYaml(String raw) {
    final l = raw.toLowerCase();
    return l.contains('proxies:') || l.contains('proxy-groups:') || l.contains('rule-providers:');
  }

  ProfileDetectionResult _openVpn(String raw, String sourceType) {
    final remote = RegExp(r'^\s*remote\s+([^\s]+)(?:\s+(\d+))?', multiLine: true).firstMatch(raw);
    final proto = RegExp(r'^\s*proto\s+([^\s]+)', multiLine: true).firstMatch(raw);
    final host = remote?.group(1);
    final port = remote?.group(2);
    return ProfileDetectionResult(
      protocol: 'OpenVPN ${proto?.group(1)?.toUpperCase() ?? ''}'.trim(),
      name: host == null ? 'OpenVPN profile' : 'OpenVPN · $host',
      sourceType: sourceType,
      rawSource: raw,
      endpoint: host == null ? null : (port == null ? host : '$host:$port'),
      engineRequirements: const <String, String>{'engine': 'openvpn'},
    );
  }

  ProfileDetectionResult _wireGuardLink(Uri uri, String sourceType) {
    // Normalize single-peer links through the same bounded parser as .conf files.
    Never invalid() => throw const FormatException('Invalid WireGuard link.');
    final params = uri.queryParametersAll;
    const fields = {'address','publickey','publicKey','presharedkey','preSharedKey',
      'dns','mtu','keepalive','allowedips'};
    if (uri.userInfo.isEmpty || uri.host.isEmpty || !uri.hasPort ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        params.keys.any((key) => !fields.contains(key)) ||
        params.values.any((values) => values.length != 1) ||
        (params.containsKey('publickey') && params.containsKey('publicKey')) ||
        (params.containsKey('presharedkey') && params.containsKey('preSharedKey'))) {
      invalid();
    }
    final q = uri.queryParameters;
    final key = Uri.decodeComponent(uri.userInfo);
    final address = q['address'] ?? invalid();
    final public = q['publickey'] ?? q['publicKey'] ?? invalid();
    final psk = q['presharedkey'] ?? q['preSharedKey'];
    if ([key,uri.host,...q.values].any((s) => RegExp(r'[\x00-\x1f#\x7f]').hasMatch(s))) invalid();
    final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
    final config = [
      '[Interface]', 'PrivateKey = $key','Address = $address',
      if (q['dns'] != null) 'DNS = ${q['dns']}',
      if (q['mtu'] != null) 'MTU = ${q['mtu']}',
      '[Peer]', 'PublicKey = $public',
      if (psk != null) 'PresharedKey = $psk',
      'AllowedIPs = ${q['allowedips'] ?? '0.0.0.0/0'}',
      'Endpoint = $host:${uri.port}',
      if (q['keepalive'] != null) 'PersistentKeepalive = ${q['keepalive']}',
    ].join('\n');
    WireGuardConfig.parse(config);
    return _wireGuard(config, sourceType, label: Uri.decodeComponent(uri.fragment).trim());
  }

  ProfileDetectionResult _wireGuard(String raw, String sourceType, {String? label}) {
    final endpoint = RegExp(r'^\s*Endpoint\s*=\s*([^\r\n]+)', multiLine: true, caseSensitive: false)
        .firstMatch(raw)
        ?.group(1)
        ?.trim();
    return ProfileDetectionResult(
      protocol: 'WireGuard',
      name: label != null && label.isNotEmpty ? label : (endpoint == null ? 'WireGuard profile' : 'WireGuard · $endpoint'),
      sourceType: sourceType,
      rawSource: raw,
      endpoint: endpoint,
      engineRequirements: const <String, String>{'engine': 'xray', 'protocols': 'wireguard'},
    );
  }

  ProfileDetectionResult _json(String raw, String sourceType) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('JSON root must be an object.');
    final data = Map<String, dynamic>.from(decoded);
    if (data.containsKey('outbounds') || data.containsKey('route') || data.containsKey('dns')) {
      return ProfileDetectionResult(
        protocol: 'sing-box / Xray JSON',
        name: 'JSON profile',
        sourceType: sourceType,
        rawSource: raw,
        unsupportedFields: const <String>['Full semantic validation requires the selected core adapter.'],
      );
    }
    throw const FormatException('JSON is valid but does not look like a supported network profile.');
  }

  ProfileDetectionResult _clash(String raw, String sourceType) => ProfileDetectionResult(
        protocol: 'Clash / Mihomo YAML',
        name: 'Clash / Mihomo profile',
        sourceType: sourceType,
        rawSource: raw,
        unsupportedFields: const <String>['YAML normalization will be finalized with the Mihomo adapter.'],
        engineRequirements: const <String, String>{'engine': 'mihomo'},
      );

  ProfileDetectionResult _vmess(String raw, String sourceType) {
    final payload = raw.substring('vmess://'.length);
    try {
      final normalized = base64.normalize(payload);
      final decoded = utf8.decode(base64.decode(normalized));
      final obj = jsonDecode(decoded);
      if (obj is Map) {
        final map = Map<String, dynamic>.from(obj);
        final host = map['add']?.toString();
        final port = map['port']?.toString();
        final ps = map['ps']?.toString();
        final net = _normalizeTransport(map['net']?.toString());
        final tls = (map['tls']?.toString() ?? '').isEmpty ? null : map['tls'].toString().toLowerCase();
        return ProfileDetectionResult(
          protocol: 'VMess',
          name: (ps != null && ps.trim().isNotEmpty) ? ps.trim() : (host ?? 'VMess profile'),
          sourceType: sourceType,
          rawSource: raw,
          endpoint: host == null ? null : (port == null ? host : '$host:$port'),
          transport: net,
          security: tls,
          engineRequirements: const <String, String>{'engine': 'xray', 'protocols': 'vmess'},
        );
      }
    } catch (_) {
      // Keep the original payload; adapter-level validation will provide exact diagnostics.
    }
    return ProfileDetectionResult(
      protocol: 'VMess',
      name: 'VMess profile',
      sourceType: sourceType,
      rawSource: raw,
      unsupportedFields: const <String>['VMess payload requires adapter-level validation.'],
      engineRequirements: const <String, String>{'engine': 'xray', 'protocols': 'vmess'},
    );
  }

  ProfileDetectionResult _uri(String raw, String sourceType) {
    final uri = Uri.parse(raw);
    final scheme = uri.scheme.toLowerCase();
    final protocol = switch (scheme) {
      'vless' => 'VLESS',
      'trojan' => 'Trojan',
      'ss' => 'Shadowsocks',
      'hysteria' => 'Hysteria',
      'hysteria2' || 'hy2' => 'Hysteria2',
      'tuic' => 'TUIC',
      'wireguard' => 'WireGuard',
      'socks' || 'socks5' => 'SOCKS5',
      'socks5s' || 'socks5+tls' => 'SOCKS5 TLS · TCP',
      'https-proxy' => 'HTTPS CONNECT · TCP',
      _ => scheme.toUpperCase(),
    };
    final label = Uri.decodeComponent(uri.fragment).trim();
    final endpoint = uri.host.isEmpty ? null : '${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
    final q = uri.queryParameters;
    final security = (q['security'] ?? (const {'trojan','hysteria2','hy2','socks5s','socks5+tls','https-proxy'}.contains(scheme) ? 'tls' : null))?.toLowerCase();
    final transport = _normalizeTransport(q['type'] ?? q['method']);
    final engine = _xraySchemes.contains(scheme) ? 'xray' : switch (scheme) {
      'hysteria' || 'hysteria2' || 'hy2' || 'tuic' => 'sing-box',
      'wireguard' => 'wireguard',
      _ => 'generic',
    };
    return ProfileDetectionResult(
      protocol: protocol == 'VLESS' && security == 'reality' ? 'VLESS · REALITY' : protocol,
      name: label.isNotEmpty ? label : (endpoint ?? '$protocol profile'),
      sourceType: sourceType,
      rawSource: raw,
      endpoint: endpoint,
      transport: transport,
      security: security,
      metadata: <String, String>{
        'security': ?security,
        if ((q['flow'] ?? '').isNotEmpty) 'flow': q['flow']!,
      },
      engineRequirements: <String, String>{'engine': engine, 'protocols': switch (scheme) {
        'vless' => 'vless',
        'vmess' => 'vmess',
        'trojan' => 'trojan',
        'ss' => 'shadowsocks',
        'socks' || 'socks5' => 'socks',
        'socks5s' || 'socks5+tls' => 'socks5s',
        'hysteria' => 'hysteria',
        'hysteria2' || 'hy2' => 'hysteria2',
        'tuic' => 'tuic',
        'wireguard' => 'wireguard',
        _ => scheme.toLowerCase(),
      }},
    );
  }

  static String? _normalizeTransport(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return switch (raw.toLowerCase()) {
      'tcp' || 'none' => 'raw',
      'ws' => 'websocket',
      'httpupgrade' => 'httpupgrade',
      'splithttp' || 'xhttp' => 'xhttp',
      'grpc' || 'gun' => 'grpc',
      'kcp' || 'mkcp' => 'mkcp',
      'quic' => 'quic',
      _ => raw.toLowerCase(),
    };
  }
}
