// Build launcher resources from the exact painter used in the Flutter UI.
// Run only against generated hosts, as in Universal Validation.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/ui/brand_mark.dart';

Uint8List _uint32(int n) => (ByteData(4)..setUint32(0, n)).buffer.asUint8List();

/// PNG chunk framing, including the standard file-format CRC.
List<int> _chunk(String type, List<int> data) {
  final body = Uint8List.fromList([...ascii.encode(type), ...data]);
  var crc = 0xffffffff;
  for (final byte in body) {
    crc ^= byte;
    for (var k = 0; k < 8; k++) {
      crc = (crc >>> 1) ^ ((crc & 1) != 0 ? 0xedb88320 : 0);
    }
  }
  return [..._uint32(data.length), ...body, ..._uint32(crc ^ 0xffffffff)];
}

Future<Uint8List> _png(int size) async {
  final recording = ui.PictureRecorder();
  final canvas = ui.Canvas(recording);
  const PVMarkPainter().paint(canvas, ui.Size.square(size.toDouble()));
  final picture = recording.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
  image.dispose();
  // App Store icons require RGB without an alpha channel.
  final scan = Uint8List((size * 3 + 1) * size);
  var dest = 0;
  for (var y = 0; y < size; y++) {
    scan[dest++] = 0;
    for (var x = 0; x < size; x++) {
      final src = (y * size + x) * 4;
      if (rgba[src + 3] != 255) throw StateError('Launcher artwork must be opaque.');
      scan[dest++] = rgba[src];
      scan[dest++] = rgba[src + 1];
      scan[dest++] = rgba[src + 2];
    }
  }
  final bytes = Uint8List.fromList([
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    ..._chunk('IHDR', [..._uint32(size), ..._uint32(size), 8, 2, 0, 0, 0]),
    ..._chunk('IDAT', zlib.encode(scan)),
    ..._chunk('IEND', []),
  ]);
  final decoded = await ui.instantiateImageCodec(bytes);
  final frame = await decoded.getNextFrame();
  expect(frame.image.width, size);
  expect(frame.image.height, size);
  frame.image.dispose();
  decoded.dispose();
  return bytes;
}

Future<void> _windows(Directory root) async {
  const sizes = [16, 24, 32, 48, 64, 128, 256];
  final header = ByteData(6 + 16 * sizes.length)
    ..setUint16(2, 1, Endian.little)
    ..setUint16(4, sizes.length, Endian.little);
  final payload = BytesBuilder();
  for (final (i, size) in sizes.indexed) {
    final png = await _png(size);
    final entry = 6 + i * 16;
    header
      ..setUint8(entry, size & 255)
      ..setUint8(entry + 1, size & 255)
      ..setUint16(entry + 4, 1, Endian.little)
      ..setUint16(entry + 6, 24, Endian.little)
      ..setUint32(entry + 8, png.length, Endian.little)
      ..setUint32(entry + 12, header.lengthInBytes + payload.length, Endian.little);
    payload.add(png);
  }
  final file = File('${root.path}/windows/runner/resources/app_icon.ico');
  await file.writeAsBytes([...header.buffer.asUint8List(), ...payload.takeBytes()]);
}

Future<void> _apple(Directory root, String platform) async {
  final path = '${root.path}/$platform/Runner/Assets.xcassets/AppIcon.appiconset';
  final spec = jsonDecode(await File('$path/Contents.json').readAsString()) as Map;
  final cache = <int, Uint8List>{};
  for (final item in spec['images'] as List) {
    final filename = item['filename'] as String;
    if (!RegExp(r'^[\w.@-]+\.png$').hasMatch(filename)) throw StateError('Invalid template filename');
    final points = double.parse((item['size'] as String).split('x').first);
    final scale = int.parse((item['scale'] as String).split('x').first);
    final size = (points * scale).round();
    if (size < 1 || size > 1024) throw StateError('Invalid icon size');
    cache[size] ??= await _png(size);
    await File('$path/$filename').writeAsBytes(cache[size]!);
  }
  expect(cache.containsKey(1024), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('package and decode PVNetwork desktop and Apple launcher icons', () async {
    final root = Directory(Platform.environment['PV_ICON_HOST'] ?? '.');
    var hosts = 0;
    for (final platform in ['ios', 'macos', 'windows']) {
      if (!Directory('${root.path}/$platform').existsSync()) continue;
      if (platform == 'windows') {
        await _windows(root);
      } else {
        await _apple(root, platform);
      }
      hosts++;
    }
    expect(hosts, greaterThan(0));
  });
}
