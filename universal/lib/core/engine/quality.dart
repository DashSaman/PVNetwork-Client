import 'dart:io';

/// Application-level HTTPS timing. Only adjacent successful requests
/// contribute to jitter. Missing measurements never become zero latency.
class QualityWindow {
  final List<int?> _values = [];
  bool get hasResult => _values.isNotEmpty;
  void record(int? value) {
    _values.add(value != null && value > 0 ? value : null);
    if (_values.length > 6) _values.removeAt(0);
  }

  void clear() => _values.clear();
  int? get ping {
    final valid = _values.whereType<int>().toList();
    if (valid.isEmpty) return null;
    return (valid.reduce((a, b) => a + b) / valid.length).round();
  }

  int? get jitter {
    var delta = 0, count = 0;
    for (var i = 1; i < _values.length; i++) {
      final a = _values[i - 1], b = _values[i];
      if (a != null && b != null) {
        delta += (a - b).abs();
        count++;
      }
    }
    return count == 0 ? null : (delta / count).round();
  }
}

/// For non-Xray engines an explicit test follows the device's current routing.
/// It must never be used as proof of VPN egress.
class DeviceHttpsProbe {
  final _client = HttpClient()
    ..findProxy = ((_) => 'DIRECT')
    ..connectionTimeout = const Duration(seconds: 4);
  void close() => _client.close(force: true);

  Future<int> sample() async {
    final request = await _client.getUrl(
      Uri.https('www.gstatic.com', '/generate_204'),
    );
    request.followRedirects = false;
    // getUrl has opened the connection. Start at the actual request, so
    // DNS, TCP and TLS setup are not counted as round-trip variation.
    final clock = Stopwatch()..start();
    final response = await request.close();
    clock.stop();
    if (response.statusCode != 204) {
      await response.listen((_) {}).cancel();
      return -1;
    }
    await response.drain<void>();
    return clock.elapsedMilliseconds;
  }
}
