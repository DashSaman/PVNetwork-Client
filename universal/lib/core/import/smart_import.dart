import 'dart:convert';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'profile_detector.dart';

const maxConfigBytes = 2 * 1024 * 1024;

/// Read the selected document, not its display name. Android document
/// providers can replace the original extension from the reported MIME type.
Future<Uint8List> readDocument(XFile file, int maxBytes) async {
  if (await file.length() > maxBytes) throw const FormatException('Too large.');
  final data = BytesBuilder(copy: false);
  await for (final block in file.openRead()) {
    if (data.length + block.length > maxBytes) {
      throw const FormatException('Too large.');
    }
    data.add(block);
  }
  if (data.isEmpty) throw const FormatException('Empty document.');
  return data.takeBytes();
}

Future<String> readConfiguration(XFile file) async {
  final bytes = await readDocument(file, maxConfigBytes);
  final raw = utf8.decode(bytes);
  if (raw.contains('\x00')) throw const FormatException('Binary document.');
  return raw;
}

class SmartImport {
  const SmartImport._(this.text, this.items, this.subscription);
  final String text;
  final List<ProfileDetectionResult> items;
  final String? subscription;
  String get summary => items.map((item) => item.protocol).toSet().join(' · ');

  factory SmartImport.parse(String input) {
    if (input.length > maxConfigBytes || input.contains('\x00')) {
      throw const FormatException('Invalid document.');
    }
    final text = input.trim().replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final items = ProfileDetector().detectMany(text);
    String? subscription;
    if (items.any(
      (e) => e.subscriptionUrl != null || e.sourceType == 'bundle',
    )) {
      if (items.length != 1) throw const FormatException('Mixed links.');
      final only = items.single;
      final value = only.subscriptionUrl;
      final uri = value == null ? null : Uri.tryParse(value);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasFragment ||
          only.rawSource != value) {
        throw const FormatException('Invalid subscription.');
      }
      subscription = value;
    }
    return SmartImport._(text, items, subscription);
  }
}
