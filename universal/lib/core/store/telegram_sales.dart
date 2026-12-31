import 'dart:io';
import 'package:url_launcher/url_launcher.dart';

/// Compile-time publisher setting. Neither an imported profile nor a remote
/// product catalogue can change who receives the order.
class TelegramSales {
  TelegramSales._(this.destination, this._open);
  final Uri destination;
  final Future<bool> Function(Uri) _open;

  static TelegramSales? configured({
    String handle = const String.fromEnvironment('PV_TELEGRAM_SALES'),
    bool direct = const bool.fromEnvironment('PV_DIRECT_DISTRIBUTION'),
    String? system,
    Future<bool> Function(Uri)? launch,
  }) {
    if (!direct ||
        !const {
          'android',
          'windows',
          'macos',
        }.contains(system ?? Platform.operatingSystem)) {
      return null;
    }
    final name = handle.trim().replaceFirst(RegExp('^@'), '');
    if (!RegExp(r'^[A-Za-z][A-Za-z0-9_]{4,31}$').hasMatch(name) ||
        const {
          'share',
          'proxy',
          'socks',
          'login',
          'joinchat',
          'addstickers',
          'contact',
          'resolve',
          'invoice',
          'confirmphone',
          'settings',
          'passport',
          'addtheme',
        }.contains(name.toLowerCase())) {
      return null;
    }
    return TelegramSales._(
      Uri.https('t.me', '/$name'),
      launch ?? (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
    );
  }

  Future<bool> open() async {
    return _launch(destination);
  }

  Uri get support => Uri.https('t.me', '/pvnetwork1');
  Uri get channel => Uri.https('t.me', '/pvnetwork0');
  Future<bool> openSupport() => _launch(support);
  Future<bool> openChannel() => _launch(channel);

  Future<bool> _launch(Uri uri) async {
    try {
      return await _open(uri);
    } catch (_) {
      return false;
    }
  }
}
