import 'dart:convert';

import '../model/pv_profile.dart';
import 'wireguard_config.dart';
import 'region_routes.dart';
import 'custom_routes.dart';

/// Builds Xray-core client configurations from [PVProfile] documents.
///
/// Supported outbound protocols: VLESS, VMess, Trojan, Shadowsocks, SOCKS,
/// HTTP, Hysteria2, single-peer WireGuard. Hysteria v1 and TUIC must be refused by the
/// adapter layer (see `XrayAdapter.capabilities`), never silently mis-routed.
class XrayConfigBuilder {
  const XrayConfigBuilder();

  /// Protocols this builder can generate real configs for.
  static const Set<String> supportedProtocols = <String>{
    'vless',
    'vmess',
    'trojan',
    'shadowsocks',
    'ss',
    'socks',
    'socks5',
    'socks5s',
    'https-proxy',
    'http',
    'https',
    'wireguard',
    'hysteria2',
  };

  /// Private ranges that always stay direct so LAN/localhost keep working
  /// while the tunnel is up. Explicit CIDR literals avoid a hard dependency
  /// on geoip.dat for the default policy.
  static const List<String> privateCidrs = <String>[
    '0.0.0.0/8',
    '10.0.0.0/8',
    '100.64.0.0/10',
    '127.0.0.0/8',
    '169.254.0.0/16',
    '172.16.0.0/12',
    '192.168.0.0/16',
    '224.0.0.0/4',
    '240.0.0.0/4',
    '::1/128',
    'fe80::/10',
    'fc00::/7',
  ];

  String build(PVProfile p) => const JsonEncoder.withIndent('  ').convert(buildMap(p));

  Map<String, dynamic> buildMap(PVProfile p, {bool android = false, bool apple = false, List<UserRoute> userRoutes = const []}) {
    if (p.subscriptionUrl != null || p.sourceType == 'subscription') {
      throw const FormatException('Update the subscription and choose a server first.');
    }
    final wg = p.protocol == 'WireGuard' ? WireGuardConfig.parse(p.rawSource) : null;
    final resolver = wg?.resolver;
    final tcpOnly = const {'https-proxy','socks5s','socks5+tls'}.contains(p.rawSource.trim().split(':').first);
    final dnsPolicy = _normalizeDnsPolicy(p.dnsPolicy);
    final dnsOn = dnsPolicy != 'off';
    if (apple && !dnsOn) {
      throw const FormatException('Apple packet tunnels require a configured DNS resolver.');
    }
    if (tcpOnly && (dnsPolicy != 'secure' || !dnsOn)) {
      throw const FormatException('TLS proxy profiles require protected DNS.');
    }
    final cfg = <String, dynamic>{
      'log': {'loglevel': apple ? 'none' : 'warning'},
      if (dnsOn) 'dns': tcpOnly
          ? {'servers':['https://8.8.8.8/dns-query','https://1.1.1.1/dns-query'],'queryStrategy':'UseIPv4'}
          : resolver == null ? _dnsBlock(dnsPolicy) : {'servers': [resolver], 'queryStrategy': 'UseIPv4'},
      'stats': <String, dynamic>{},
      'policy': {
        'levels': {
          '0': {'statsUserUplink': true, 'statsUserDownlink': true},
        },
        'system': {'statsOutboundUplink': true, 'statsOutboundDownlink': true},
      },
      'inbounds': [
        {
          'tag': 'tun-in',
          'protocol': 'tun',
          'settings': {
            // Android supplies a VpnService fd. An empty name makes the
            // pinned parser enumerate interfaces via restricted netlink.
            if (apple) 'name': 'pvpacket' else if (android) 'name': 'pvnetwork0',
            'mtu': 1500,
            'userLevel': 0,
          },
          'sniffing': {'enabled': true, 'destOverride': ['http', 'tls']},
        },
      ],
      'outbounds': [
        if (wg == null) _outbound(p) else {'tag': 'proxy', 'protocol': 'wireguard', 'settings': wg.settings},
        {'tag': 'direct', 'protocol': 'freedom', 'settings': {}},
        {'tag': 'block', 'protocol': 'blackhole', 'settings': {}},
        if (dnsOn)
          {
            'tag': 'dns-out',
            'protocol': 'dns',
            'settings': {if (tcpOnly) 'network':'tcp', 'address': resolver ?? (dnsPolicy == 'cloudflare' ? '1.1.1.1' : '8.8.8.8')},
            'proxySettings': {'tag': 'proxy'},
          },
      ],
      'routing': _routingBlock(p.routingPolicy, dnsOn, fullTunnel: wg != null, tcpOnly: tcpOnly, userRoutes: wg == null ? userRoutes : const []),
    };
    return cfg;
  }

  Map<String, dynamic> _outbound(PVProfile p) {
    final raw = p.rawSource.trim();
    if (raw.startsWith('hy2://') || raw.startsWith('hysteria2://')) return _hysteria2(Uri.parse(raw));
    if (raw.startsWith('vless://')) return _vless(Uri.parse(raw));
    if (raw.startsWith('trojan://')) return _trojan(Uri.parse(raw));
    if (raw.startsWith('vmess://')) return _vmess(raw);
    if (raw.startsWith('ss://')) return _shadowsocks(raw);
    if (raw.startsWith('https-proxy://') || raw.startsWith('socks5s://') ||
        raw.startsWith('socks5+tls://')) {
      return _tlsProxy(Uri.parse(raw));
    }
    if (raw.startsWith('socks://') || raw.startsWith('socks5://')) return _socks(Uri.parse(raw));
    if (raw.startsWith('http://') || raw.startsWith('https://')) return _httpOutbound(Uri.parse(raw));
    final engine = p.engineRequirements['engine'] ?? p.protocol;
    throw FormatException(
        'Xray cannot serve ${p.protocol} (engine: $engine). This profile needs a different core adapter.');
  }

  Map<String, dynamic> _hysteria2(Uri u) {
    final q = u.queryParameters;
    final port = u.hasPort ? u.port : 443;
    if (u.host.isEmpty || u.userInfo.isEmpty || port < 1 || port > 65535 ||
        (u.path.isNotEmpty && u.path != '/') ||
        q.keys.any((key) => !{'sni','insecure'}.contains(key)) ||
        !{'0','false'}.contains(q['insecure'] ?? '0') ||
        u.queryParametersAll.values.any((values) => values.length != 1)) {
      throw const FormatException('Use Hysteria2 with verified TLS, a single port and no additional transport options.');
    }
    return {
      'tag':'proxy', 'protocol':'hysteria',
      'settings':{'version':2,'address':u.host,'port':port},
      'streamSettings':{
        'method':'hysteria', 'security':'tls',
        'tlsSettings':{'serverName':q['sni'] ?? u.host,'alpn':['h3']},
        'hysteriaSettings':{'version':2,'auth':Uri.decodeComponent(u.userInfo)},
      },
    };
  }

  Map<String, dynamic> _vless(Uri u) {
    final q = u.queryParameters;
    final id = Uri.decodeComponent(u.userInfo);
    if (u.host.isEmpty || !u.hasPort || id.isEmpty) throw const FormatException('Incomplete VLESS profile.');
    final security = (q['security'] ?? 'none').toLowerCase();
    final encryption = q['encryption'] ?? 'none';
    // Upstream Xray requires transport security for public VLESS endpoints
    // unless VLESS Encryption is explicitly enabled. A syntactically valid
    // config is not necessarily a secure or usable connection.
    if (security == 'none' && encryption == 'none' &&
        !_isPrivateHost(u.host)) {
      throw const FormatException(
        'Unencrypted VLESS to a public server is refused. Use TLS, REALITY, '
        'or matching VLESS Encryption configured by your provider.');
    }
    if ((q['flow'] ?? '').isNotEmpty && security == 'none' &&
        encryption == 'none') {
      throw const FormatException(
        'XTLS flow requires a compatible secure VLESS configuration.');
    }
    return {
      'tag': 'proxy',
      'protocol': 'vless',
      'settings': {'address': u.host, 'port': u.port, 'id': id, 'encryption': encryption, if ((q['flow'] ?? '').isNotEmpty) 'flow': q['flow'], 'level': 0},
      'streamSettings': _stream(u, security),
    };
  }

  Map<String, dynamic> _trojan(Uri u) {
    final password = Uri.decodeComponent(u.userInfo);
    if (u.host.isEmpty || !u.hasPort || password.isEmpty) throw const FormatException('Incomplete Trojan profile.');
    final security = (u.queryParameters['security'] ?? 'tls').toLowerCase();
    if (security == 'none') throw const FormatException('Trojan requires verified transport security.');
    final stream = _stream(u, security);
    return {
      'tag': 'proxy',
      'protocol': 'trojan',
      'settings': {'address': u.host, 'port': u.port, 'password': password, 'level': 0},
      'streamSettings': stream,
      // XHTTP handles its own multiplexing. The pinned peer rejects nested TCP mux.
      if (!stream.containsKey('xhttpSettings')) 'mux': {'enabled': true, 'concurrency': 8},
    };
  }

  Map<String, dynamic> _vmess(String raw) {
    final payload = raw.substring(8).split('#').first;
    final obj = jsonDecode(utf8.decode(base64.decode(base64.normalize(payload))));
    if (obj is! Map) throw const FormatException('Invalid VMess payload.');
    final m = Map<String, dynamic>.from(obj);
    final host = m['add']?.toString() ?? '';
    final port = int.tryParse(m['port']?.toString() ?? '');
    final id = m['id']?.toString() ?? '';
    if (host.isEmpty || port == null || id.isEmpty) throw const FormatException('Incomplete VMess profile.');
    final q = <String, String>{
      'type': m['net']?.toString() ?? 'raw',
      'security': (m['tls']?.toString() ?? '').isEmpty ? 'none' : m['tls'].toString(),
      if ((m['sni']?.toString() ?? '').isNotEmpty) 'sni': m['sni'].toString(),
      if ((m['host']?.toString() ?? '').isNotEmpty) 'host': m['host'].toString(),
      if ((m['path']?.toString() ?? '').isNotEmpty) 'path': m['path'].toString(),
      if ((m['fp']?.toString() ?? '').isNotEmpty) 'fp': m['fp'].toString(),
    };
    final u = Uri(scheme: 'vmess', host: host, port: port, queryParameters: q);
    return {
      'tag': 'proxy',
      'protocol': 'vmess',
      'settings': {'address': host, 'port': port, 'id': id, 'security': (m['scy']?.toString() ?? '').isEmpty ? 'auto' : m['scy'].toString(), 'level': 0},
      'streamSettings': _stream(u, q['security']!),
    };
  }

  /// Shadowsocks client outbound. Accepts SIP002 (`ss://b64(method:key)@host:port#tag`,
  /// plain `method:key@host`, plugin query) and the legacy fully-base64 form.
  Map<String, dynamic> _shadowsocks(String raw) {
    var body = raw.substring('ss://'.length);
    if (body.contains('#')) {
      body = body.substring(0, body.indexOf('#'));
    }
    var query = <String, String>{};
    if (body.contains('?')) {
      query = Uri.splitQueryString(body.substring(body.indexOf('?') + 1));
      body = body.substring(0, body.indexOf('?'));
    }
    if ((query['plugin'] ?? '').trim().isNotEmpty) {
      throw const FormatException('Shadowsocks plugins (obfs/v2ray-plugin) are not supported yet.');
    }

    var userinfo = '';
    var hostPort = body;
    if (body.contains('@')) {
      final at = body.lastIndexOf('@');
      userinfo = body.substring(0, at);
      hostPort = body.substring(at + 1);
    }

    String method;
    String password;
    if (userinfo.isNotEmpty) {
      final decoded = userinfo.contains(':')
          ? Uri.decodeComponent(userinfo)
          : utf8.decode(base64.decode(base64.normalize(userinfo)));
      final split = decoded.indexOf(':');
      if (split <= 0 || split == decoded.length - 1) {
        throw const FormatException('Invalid Shadowsocks credentials.');
      }
      method = decoded.substring(0, split);
      password = decoded.substring(split + 1);
    } else {
      // Legacy: whole payload is base64 of "method:password@host:port".
      final decoded = utf8.decode(base64.decode(base64.normalize(hostPort)));
      final at = decoded.lastIndexOf('@');
      if (at <= 0) throw const FormatException('Invalid Shadowsocks URI.');
      final cred = decoded.substring(0, at);
      hostPort = decoded.substring(at + 1);
      final split = cred.indexOf(':');
      if (split <= 0) throw const FormatException('Invalid Shadowsocks credentials.');
      method = cred.substring(0, split);
      password = cred.substring(split + 1);
    }

    final host = _hostOf(hostPort);
    final port = _portOf(hostPort);
    if (method.isEmpty || password.isEmpty || host.isEmpty || port == null) {
      throw const FormatException('Incomplete Shadowsocks profile.');
    }
    return {
      'tag': 'proxy',
      'protocol': 'shadowsocks',
      'settings': {'address': host, 'port': port, 'method': method, 'password': password, 'level': 0},
      'streamSettings': {'method': 'raw', 'security': 'none'},
    };
  }

  Map<String, dynamic> _tlsProxy(Uri u) {
    final sni = u.queryParameters['sni'] ?? u.host;
    if (u.host.isEmpty || !u.hasPort || u.port < 1 || u.port > 65535 ||
        u.path.isNotEmpty && u.path != '/' ||
        u.queryParametersAll.entries.any((e) => e.key != 'sni' || e.value.length != 1) ||
        sni.isEmpty || RegExp(r'[\s\x00-\x1f/\\]').hasMatch(sni) ||
        u.userInfo.isNotEmpty && (!u.userInfo.contains(':') || u.userInfo.startsWith(':')) ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(Uri.decodeComponent(u.userInfo))) {
      throw const FormatException('Invalid TLS proxy link.');
    }
    final http = u.scheme == 'https-proxy';
    final out = http ? _httpOutbound(u) : _socks(u);
    out['streamSettings'] = {
      'method':'raw','security':'tls',
      'tlsSettings':{'serverName':sni, if(http) 'alpn':['http/1.1']},
    };
    return out;
  }

  Map<String, dynamic> _socks(Uri u) {
    if (u.host.isEmpty || !u.hasPort || u.port < 1 || u.port > 65535) {
      throw const FormatException('Incomplete SOCKS profile.');
    }
    // Preserve colons inside passwords, including percent-encoded colons.
    final colon = u.userInfo.indexOf(':');
    final user = Uri.decodeComponent(
      colon < 0 ? u.userInfo : u.userInfo.substring(0, colon),
    );
    final pass = colon < 0
        ? ''
        : Uri.decodeComponent(u.userInfo.substring(colon + 1));
    return {
      'tag': 'proxy',
      'protocol': 'socks',
      // Flat outbound contract in the pinned Xray family: not legacy servers.
      'settings': {
        'address': u.host,
        'port': u.port,
        if (user.isNotEmpty) 'user': user,
        if (user.isNotEmpty) 'pass': pass,
        'level': 0,
      },
      'streamSettings': {'method': 'raw', 'security': 'none'},
    };
  }

  Map<String, dynamic> _httpOutbound(Uri u) {
    if (u.host.isEmpty || !u.hasPort || u.port < 1 || u.port > 65535) {
      throw const FormatException('Incomplete HTTP proxy profile.');
    }
    final colon = u.userInfo.indexOf(':');
    final user = Uri.decodeComponent(
      colon < 0 ? u.userInfo : u.userInfo.substring(0, colon),
    );
    final pass = colon < 0
        ? ''
        : Uri.decodeComponent(u.userInfo.substring(colon + 1));
    if (u.scheme == 'http' && !_isPrivateHost(u.host)) {
      throw const FormatException(
        'Plain HTTP proxy to a public host is not encrypted. '
        'Use HTTPS proxy or a trusted private-network endpoint.');
    }
    return {
      'tag': 'proxy',
      'protocol': 'http',
      'settings': {
        'address': u.host,
        'port': u.port,
        if (user.isNotEmpty) 'user': user,
        if (user.isNotEmpty) 'pass': pass,
        'level': 0,
      },
      'streamSettings': {
        'method': 'raw',
        'security': u.scheme == 'https' ? 'tls' : 'none',
        if (u.scheme == 'https')
          'tlsSettings': {'serverName': u.host},
      },
    };
  }

  Map<String, dynamic> _stream(Uri u, String security) {
    final q = u.queryParameters;
    var method = (q['type'] ?? q['method'] ?? 'raw').toLowerCase();
    if (method == 'tcp' || method == 'none') method = 'raw';
    if (method == 'ws') method = 'websocket';
    final s = <String, dynamic>{'method': method, 'security': security};
    if (method == 'raw') {
      s['rawSettings'] = {'header': {'type': 'none'}};
    } else if (method == 'websocket') {
      s['wsSettings'] = {if ((q['path'] ?? '').isNotEmpty) 'path': q['path'], if ((q['host'] ?? '').isNotEmpty) 'headers': {'Host': q['host']}};
    } else if (method == 'grpc') {
      s['grpcSettings'] = {if ((q['serviceName'] ?? q['path'] ?? '').isNotEmpty) 'serviceName': q['serviceName'] ?? q['path']};
    } else if (method == 'xhttp' || method == 'splithttp') {
      s['xhttpSettings'] = {if ((q['path'] ?? '').isNotEmpty) 'path': q['path'], if ((q['host'] ?? '').isNotEmpty) 'host': q['host'], 'mode': (q['mode'] ?? 'auto')};
    } else if (method == 'httpupgrade') {
      s['httpupgradeSettings'] = {if ((q['path'] ?? '').isNotEmpty) 'path': q['path'], if ((q['host'] ?? '').isNotEmpty) 'host': q['host']};
    } else {
      throw FormatException('Transport $method is not generated yet.');
    }
    if (security == 'reality') {
      final key = q['pbk'] ?? q['publicKey'] ?? q['password'] ?? '';
      final sni = q['sni'] ?? q['serverName'] ?? '';
      if (key.isEmpty || sni.isEmpty) throw const FormatException('REALITY requires SNI and public key.');
      s['realitySettings'] = {'serverName': sni, 'fingerprint': q['fp'] ?? 'chrome', 'password': key, 'shortId': q['sid'] ?? q['shortId'] ?? '', 'spiderX': q['spx'] ?? q['spiderX'] ?? ''};
    } else if (security == 'tls') {
      s['tlsSettings'] = {'serverName': q['sni'] ?? q['serverName'] ?? u.host, 'allowInsecure': q['allowInsecure'] == '1' || q['allowInsecure'] == 'true', if ((q['fp'] ?? '').isNotEmpty) 'fingerprint': q['fp']};
    } else if (security != 'none') {
      throw FormatException('Security $security is not generated yet.');
    }
    return s;
  }

  /// DNS strategy. `null` maps to `secure` (IP-hosted DoH, no bootstrap
  /// dependency); `off` removes the DNS block entirely.
  Map<String, dynamic> _dnsBlock(String policy) => switch (policy) {
        'system' => {'servers': ['localhost'], 'queryStrategy': 'UseIPv4'},
        'cloudflare' => {
            'servers': ['https://cloudflare-dns.com/dns-query', '1.1.1.1', '1.0.0.1'],
            'queryStrategy': 'UseIPv4',
          },
        _ => {'servers': ['https://8.8.8.8/dns-query', 'https://1.1.1.1/dns-query', '8.8.8.8'], 'queryStrategy': 'UseIPv4'},
      };

  Map<String, dynamic> _routingBlock(String? routingPolicy, bool dnsOn, {required bool fullTunnel, required bool tcpOnly, required List<UserRoute> userRoutes}) {
    final rules = <Map<String, dynamic>>[
      if (dnsOn)
        {'type': 'field', 'port': 53, 'inboundTag': ['tun-in'], 'outboundTag': 'dns-out'},
      ...UserRoute.compile(userRoutes, tcpOnly: tcpOnly),
      if (!fullTunnel) {'type': 'field', 'ip': privateCidrs, 'outboundTag': 'direct'},
    ];
    final region = !fullTunnel && routingPolicy?.startsWith('bypass') == true
        ? routingPolicy!.substring(6) : null;
    final ranges = regionCidrs[region];
    if (ranges != null) {
      rules.add({
        'type': 'field',
        'domain': [
          'domain:${region!.toLowerCase()}',
          if (region == 'IR') 'domain:xn--mgba3a4f16a',
          if (region == 'RU') 'domain:xn--p1ai',
          if (region == 'IQ') 'domain:xn--mgbtx2b',
          if (region == 'CN') ...['domain:xn--fiqs8s','domain:xn--fiqz9s'],
        ],
        'outboundTag': 'direct',
      });
      rules.add({'type': 'field', 'ip': ranges.split('\n'), 'outboundTag': 'direct'});
    }
    // Never attempt an unencrypted SOCKS UDP association. DNS is intercepted first.
    if (tcpOnly) rules.add({'type':'field','network':'udp','outboundTag':'block'});
    return {'domainStrategy': userRoutes.any((r) => r.isIp) ? 'IPOnDemand' : ranges == null ? 'AsIs' : 'IPIfNonMatch', 'rules': rules};
  }

  String _normalizeDnsPolicy(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'default') return 'secure';
    return switch (raw.toLowerCase()) {
      'system' => 'system',
      'cloudflare' => 'cloudflare',
      'off' || 'disabled' => 'off',
      _ => 'secure',
    };
  }

  static bool _isPrivateHost(String host) {
    final normalized = host.toLowerCase();
    if (normalized == 'localhost' || normalized == '::1') return true;
    if (normalized.startsWith('fc') || normalized.startsWith('fd') ||
        normalized.startsWith('fe80:')) {
      // Restrict IPv6 prefix handling to literal addresses, not hostnames.
      if (normalized.contains(':')) return true;
    }
    final pieces = host.split('.');
    if (pieces.length != 4) return false;
    final bytes = pieces.map(int.tryParse).toList();
    if (bytes.any((value) => value == null || value < 0 || value > 255)) {
      return false;
    }
    final first = bytes[0]!;
    final second = bytes[1]!;
    return first == 10 || first == 127 ||
        (first == 172 && second >= 16 && second <= 31) ||
        (first == 192 && second == 168) ||
        (first == 169 && second == 254);
  }

  static String _hostOf(String hostPort) {
    if (hostPort.startsWith('[')) {
      final end = hostPort.indexOf(']');
      return end > 0 ? hostPort.substring(1, end) : '';
    }
    final colon = hostPort.lastIndexOf(':');
    return colon > 0 ? hostPort.substring(0, colon) : hostPort;
  }

  static int? _portOf(String hostPort) {
    if (hostPort.startsWith('[')) {
      final end = hostPort.indexOf(']');
      if (end < 0 || end + 2 > hostPort.length) return null;
      return int.tryParse(hostPort.substring(end + 2));
    }
    final colon = hostPort.lastIndexOf(':');
    if (colon < 0) return null;
    return int.tryParse(hostPort.substring(colon + 1));
  }
}
