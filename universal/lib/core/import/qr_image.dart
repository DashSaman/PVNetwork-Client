import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:zxing2/qrcode.dart';

String decodeQrPixels(({int width, int height, Uint8List bytes}) input) {
  final source = RGBLuminanceSource(
    input.width,
    input.height,
    Int32List.view(
      input.bytes.buffer,
      input.bytes.offsetInBytes,
      input.width * input.height,
    ),
  );
  for (final view in [source, source.invert()]) {
    try {
      final text = QRCodeReader()
          .decode(BinaryBitmap(HybridBinarizer(view)))
          .text;
      if (text.trim().isNotEmpty) return text;
    } catch (_) {
      // Try the other polarity. Never print the barcode or its credentials.
    }
  }
  throw const FormatException('QR code not found.');
}

Future<String> decodeQrImage(Uint8List input) async {
  if (input.isEmpty || input.length > 12 * 1024 * 1024) {
    throw const FormatException('Invalid image.');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(input);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final w = descriptor.width, h = descriptor.height;
      if (w * h > 32000000 || w < 20 || h < 20 || w > 16000 || h > 16000) {
        throw const FormatException('Invalid image dimensions.');
      }
      final codec = await descriptor.instantiateCodec(
        targetWidth: w >= h && w > 2048 ? 2048 : null,
        targetHeight: h > w && h > 2048 ? 2048 : null,
      );
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          );
          if (bytes == null) throw const FormatException('Invalid pixels.');
          return await compute(decodeQrPixels, (
            width: image.width,
            height: image.height,
            bytes: Uint8List.sublistView(bytes),
          ));
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}
