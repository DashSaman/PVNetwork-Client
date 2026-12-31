import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Public catalog contains product identifiers only. Localized prices and
/// currency always come from the store. A missing market is disabled.
class Catalog {
  Catalog(this.markets);
  final Map<String, Map<String, Set<String>>> markets;
  static const channels = {'play', 'apple', 'windows'};
  static final _id = RegExp(r'^[A-Za-z0-9._-]{1,128}$');
  factory Catalog.parse(Object? data) {
    if (data is! Map || data['version'] != 1 || data['markets'] is! Map) {
      throw const FormatException('Invalid catalog');
    }
    final result = <String, Map<String, Set<String>>>{};
    for (final entry in (data['markets'] as Map).entries) {
      final code = entry.key as String;
      if (!RegExp(r'^[A-Z]{2,3}$').hasMatch(code) || entry.value is! Map) {
        throw const FormatException('Invalid market');
      }
      final market = entry.value as Map;
      final products = <String, Set<String>>{};
      for (final key in market.keys) {
        if (!channels.contains(key)) {
          throw const FormatException('Invalid channel');
        }
        final values = market[key];
        if (values is! List ||
            values.length > 32 ||
            values.any(
              (v) => v is! String || !_id.hasMatch(v) || v == '.' || v == '..',
            )) {
          throw const FormatException('Invalid product IDs');
        }
        products[key as String] = values.cast<String>().toSet();
      }
      result[code] = products;
    }
    return Catalog(result);
  }
  Set<String> products(String country, String channel) =>
      markets[country.toUpperCase()]?[channel] ?? const <String>{};
}

class StoreGateway {
  StoreGateway(this.origin);
  final Uri origin;
  static StoreGateway? configured(String value) {
    final url = Uri.tryParse(value);
    if (url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        (url.path.isNotEmpty && url.path != '/')) {
      return null;
    }
    return StoreGateway(url);
  }

  static bool validAccessCode(String value) =>
      RegExp(r'^pv1_[A-Za-z0-9_-]{43}$').hasMatch(value);

  Future<Object?> _fetch(
    String path, [
    Map<String, dynamic>? payload,
    String? code,
  ]) async {
    if (code != null &&
        (!validAccessCode(code) || configured(origin.toString()) == null)) {
      throw StateError('A secure sign-in is required.');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      return await (() async {
        final req = await client.openUrl(
          payload == null ? 'GET' : 'POST',
          origin.resolve(path),
        );
        req.followRedirects = false;
        if (code != null) {
          req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $code');
        }
        if (payload != null) {
          final bytes = utf8.encode(jsonEncode(payload));
          if (bytes.length > 192 * 1024) {
            req.abort();
            throw const FormatException('Purchase request too large');
          }
          req.headers.contentType = ContentType.json;
          req.contentLength = bytes.length;
          req.add(bytes);
        }
        final response = await req.close();
        if (response.statusCode != 200) {
          throw StateError('Service is unavailable.');
        }
        final body = BytesBuilder(copy: false);
        await for (final part in response) {
          if (body.length + part.length > 512 * 1024) {
            throw const FormatException('Response too large');
          }
          body.add(part);
        }
        return jsonDecode(utf8.decode(body.takeBytes()));
      })().timeout(const Duration(seconds: 20));
    } finally {
      client.close(force: true);
    }
  }

  Future<Catalog> catalog() async =>
      Catalog.parse(await _fetch('/v1/catalog/markets.json'));
  Future<void> checkAccount(String code) async {
    final result = await _fetch('/v1/account', null, code);
    if (result is! Map || result['authenticated'] != true) {
      throw StateError('Sign-in failed.');
    }
  }

  Future<String> restoreWindows(String product, String code) async {
    final result = await _fetch('/v1/purchases/windows/restore', {
      'productId': product,
    }, code);
    return verifiedProfile(result, product, requireExpiry: true);
  }

  Future<String> redeem(
    String channel,
    String product,
    String receipt,
    String? transaction, {
    String? code,
  }) async {
    if (code == null) throw StateError('Connect your PVNetwork account first.');
    if (receipt.isEmpty || !const {'apple', 'play'}.contains(channel)) {
      throw StateError('Invalid receipt.');
    }
    final response = await _fetch('/v1/purchases/verify', {
      'store': channel,
      'productId': product,
      'receipt': receipt,
      'transactionId': transaction,
    }, code);
    return verifiedProfile(response, product, requireExpiry: true);
  }

  static String verifiedProfile(
    Object? response,
    String requested, {
    bool requireExpiry = false,
  }) {
    if (response is! Map ||
        response['verified'] != true ||
        response['active'] != true ||
        response['productId'] != requested ||
        ((requireExpiry || response.containsKey('expiresAt')) &&
            (response['expiresAt'] is! int ||
                response['expiresAt'] <=
                    DateTime.now().millisecondsSinceEpoch ~/ 1000)) ||
        response['profile'] is! String ||
        (response['profile'] as String).trim().isEmpty) {
      throw StateError('Purchase not verified.');
    }
    return response['profile'] as String;
  }
}
