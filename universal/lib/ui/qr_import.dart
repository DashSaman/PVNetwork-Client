import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../core/import/qr_image.dart';
import '../core/import/smart_import.dart';
import 'page_frame.dart';

Future<String?> readQr(BuildContext context) async {
  if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
    return Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const _ScannerPage()));
  }
  return _pickQrImage();
}

Future<String?> _pickQrImage() async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'QR',
        extensions: ['jpg', 'jpeg', 'png', 'webp'],
        mimeTypes: ['image/*'],
        uniformTypeIdentifiers: ['public.image'],
      ),
    ],
  );
  if (file == null) return null;
  return decodeQrImage(await readDocument(file, 12 * 1024 * 1024));
}

class _ScannerPage extends StatefulWidget {
  const _ScannerPage();
  @override
  State<_ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<_ScannerPage> {
  bool finished = false, picking = false, failed = false;
  void accept(String? value) {
    if (!mounted ||
        finished ||
        picking ||
        value == null ||
        value.trim().isEmpty ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    finished = true;
    Navigator.pop(context, value);
  }

  Future<void> pick() async {
    if (finished || picking) return;
    setState(() {
      picking = true;
      failed = false;
    });
    String? value;
    try {
      value = await _pickQrImage();
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() => picking = false);
    accept(value);
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String fa) => labelFor(context, en, fa);
    return Scaffold(
      appBar: AppBar(title: Text(t('Scan QR code', 'اسکن کد QR'))),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              flex: 4,
              child: ColoredBox(
                color: Colors.black,
                child: Center(
                  child: MobileScanner(
                    onDetect: (capture) {
                      for (final b in capture.barcodes) {
                        if (b.format == BarcodeFormat.qrCode) {
                          accept(b.rawValue);
                        }
                      }
                    },
                    errorBuilder: (ctx, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        t(
                          'Allow camera access or choose a QR image.',
                          'دسترسی دوربین را فعال کنید یا عکس کد QR را انتخاب کنید.',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (failed)
                      Text(
                        t(
                          'No readable QR code found.',
                          'کد QR خوانا پیدا نشد.',
                        ),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    FilledButton.tonalIcon(
                      onPressed: picking ? null : pick,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(t('Choose QR image', 'انتخاب عکس کد QR')),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
