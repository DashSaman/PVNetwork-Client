import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'profile_detector.dart';

Future<String> fetchSubscription(Uri url) async {
  if (url.scheme != 'https' || url.host.isEmpty || url.userInfo.isNotEmpty || url.hasFragment) {
    throw StateError('Use an HTTPS subscription link without embedded credentials.');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    return await (() async {
      final request = await client.getUrl(url);
      request.followRedirects = false;
      final response = await request.close();
      if (response.statusCode != 200) throw StateError('Subscription download failed.');
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (bytes.length + chunk.length > 2 * 1024 * 1024) throw const FormatException('Too large.');
        bytes.add(chunk);
      }
      final raw = utf8.decode(bytes.takeBytes());
      final items = ProfileDetector().detectMany(raw);
      if (items.any((item) => item.subscriptionUrl != null || item.sourceType == 'bundle')) {
        throw StateError('Nested subscriptions are not supported.');
      }
      return raw;
    })().timeout(const Duration(seconds: 20));
  } finally {
    client.close(force: true);
  }
}
