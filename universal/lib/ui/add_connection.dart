import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controller.dart';
import '../core/security/safe_error.dart';
import '../core/import/subscription.dart';
import 'page_frame.dart';

Future<void> showAddConnection(BuildContext context, PVController controller) async {
  String t(String en, String fa) => labelFor(context, en, fa);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t('Add connection','افزودن اتصال'), style: Theme.of(sheetContext).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          _Tile(Icons.content_paste, t('Paste from clipboard','ورود از حافظهٔ موقت'), 'VLESS, VMess, Trojan, Shadowsocks, Hysteria2', () async {
            Navigator.pop(sheetContext);
            await importClipboard(context, controller);
          }),
          _Tile(Icons.file_open, t('Import file','ورود از فایل'), t('OpenVPN .ovpn and WireGuard .conf. JSON and YAML are saved only.', 'فایل‌های OpenVPN و WireGuard. فایل‌های JSON و YAML فقط ذخیره می‌شوند.'), () async {
            Navigator.pop(sheetContext);
            await importFile(context, controller);
          }),
          _Tile(Icons.link, t('Subscription URL','لینک اشتراک'), t('Preview a server list before saving it', 'پیش‌نمایش فهرست سرورها پیش از ذخیره'), () {
            Navigator.pop(sheetContext);
            showSubscriptionDialog(context, controller);
          }),
          _Tile(Icons.edit_note, t('Manual configuration','ورود دستی'), t('Paste or type a complete configuration','متن کامل تنظیمات اتصال را وارد کنید'), () {
            Navigator.pop(sheetContext);
            showManualDialog(context, controller);
          }),
        ])),
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}

Future<void> importClipboard(BuildContext context, PVController controller) async {
  try {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final value = data?.text?.trim() ?? '';
    if (value.isEmpty) throw const FormatException('Clipboard does not contain configuration text.');
    await controller.addRaw(value, source: 'clipboard');
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Connection imported.')));
  } catch (error) {
    if (context.mounted) _error(context, error);
  }
}

Future<void> importFile(BuildContext context, PVController controller) async {
  try {
    // Read XFile bytes from the selected document provider, rather than
    // assuming a filesystem path exists (Android SAF/iCloud/cloud drives).
    final picked = await openFile();
    if (picked == null) return;
    const extensions = <String>{'ovpn', 'conf', 'json', 'yaml', 'yml', 'txt'};
    final extension = picked.name.split('.').last.toLowerCase();
    if (!extensions.contains(extension)) {
      throw const FormatException('Unsupported file format. Select .ovpn, .conf, .json, .yaml, .yml or .txt.');
    }
    if (await picked.length() > 2 * 1024 * 1024) {
      throw const FormatException('Configuration file exceeds the 2 MiB import limit.');
    }
    final raw = await picked.readAsString();
    if (raw.trim().isEmpty) throw const FormatException('The selected file is empty or unreadable.');
    await controller.addRaw(raw, source: 'file:$extension');
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('File imported.')));
  } catch (error) {
    if (context.mounted) _error(context, error);
  }
}

Future<void> showManualDialog(BuildContext context, PVController controller) async {
  var value = '';
  var busy = false;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Manual configuration'),
      content: SingleChildScrollView(child: SizedBox(width: 640, child: TextField(onChanged: (text) => value = text, minLines: 5, maxLines: 12, autocorrect: false, enableSuggestions: false, enableIMEPersonalizedLearning: false, decoration: const InputDecoration(hintText: 'Paste one server per line.\nIKEv2 on Android 13+, Apple and Windows: ikev2://host\nWindows: sstp://host or l2tp-ipsec://host.')))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          if (busy) return;
          busy = true;
          try {
            await controller.addRaw(value, source: 'manual');
            if (dialogContext.mounted && ModalRoute.of(dialogContext)?.isCurrent == true) Navigator.pop(dialogContext);
          } catch (error) {
            if (dialogContext.mounted && ModalRoute.of(dialogContext)?.isCurrent == true) _error(dialogContext, error);
          } finally {
            busy = false;
          }
        }, child: const Text('Import')),
      ],
    ),
  );
}

Future<void> showSubscriptionDialog(BuildContext context, PVController controller) async {
  var value = '';
  var busy = false;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Subscription URL'),
      content: SizedBox(width: 560, child: TextField(onChanged: (text) => value = text, keyboardType: TextInputType.url, autocorrect: false, enableSuggestions: false, enableIMEPersonalizedLearning: false, decoration: const InputDecoration(prefixIcon: Icon(Icons.link), hintText: 'https://...'))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          if (busy) return;
          busy = true;
          try {
            final uri = Uri.tryParse(value.trim());
            if (uri == null) throw const FormatException('Invalid URL.');
            final body = await fetchSubscription(uri);
            final incoming = PVController.detector.detectMany(body, sourceType: 'subscription-import');
            final counts = <String, int>{};
            var unavailable = 0;
            for (final item in incoming) {
              counts.update(item.protocol, (n) => n + 1, ifAbsent: () => 1);
              if (controller.hasEngine(item.toProfile()) == false) unavailable++;
            }
            if (!dialogContext.mounted || ModalRoute.of(dialogContext)?.isCurrent != true) return;
            final approved = await showDialog<bool>(
              context: dialogContext,
              builder: (preview) => AlertDialog(
                title: Text('Import ${incoming.length} profiles?'),
                content: SingleChildScrollView(child: Column(
                  mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(uri.host, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const Divider(),
                    for (final entry in counts.entries) Text('${entry.key}  ×  ${entry.value}'),
                    if (unavailable > 0) Text('$unavailable import only on this device.'),
                    const SizedBox(height: 12),
                    const Text('Your existing connections will be kept. No tunnel starts automatically.'),
                  ],
                )),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(preview, false), child: const Text('Cancel')),
                  FilledButton(onPressed: () => Navigator.pop(preview, true), child: const Text('Save profiles')),
                ],
              ),
            );
            if (approved != true || !dialogContext.mounted || ModalRoute.of(dialogContext)?.isCurrent != true) return;
            await controller.addRaw(body, source: 'subscription-import');
            if (dialogContext.mounted && ModalRoute.of(dialogContext)?.isCurrent == true) Navigator.pop(dialogContext);
          } catch (error) {
            if (dialogContext.mounted && ModalRoute.of(dialogContext)?.isCurrent == true) _error(dialogContext, error);
          } finally {
            busy = false;
          }
        }, child: const Text('Download and import')),
      ],
    ),
  );
}

void _error(BuildContext context, Object error) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Import failed'),
      content: Text(safeVpnError(error)),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
    ),
  );
}
