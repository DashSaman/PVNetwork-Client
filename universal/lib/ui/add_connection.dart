import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controller.dart';
import '../core/import/smart_import.dart';
import '../core/import/subscription.dart';
import 'qr_import.dart';
import 'dart:io';
import 'page_frame.dart';

Future<void> showAddConnection(
  BuildContext context,
  PVController controller,
) async {
  String t(String en, String fa) => labelFor(context, en, fa);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t('Add a server', 'افزودن سرور'),
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              _Tile(
                Icons.content_paste_rounded,
                t('Import from clipboard', 'ورود از کلیپ‌بورد'),
                t(
                  'Subscription, WireGuard, V2Ray or OpenVPN',
                  'اشتراک، وایرگارد، V2Ray یا OpenVPN',
                ),
                () async {
                  Navigator.pop(sheetContext);
                  await importClipboard(context, controller);
                },
              ),
              _Tile(
                Icons.qr_code_scanner_rounded,
                t('Import QR code', 'ورود با کد QR'),
                Platform.isWindows || Platform.isLinux
                    ? t('Choose QR image', 'انتخاب عکس کد QR')
                    : t(
                        'Scan or choose an image',
                        'اسکن با دوربین یا انتخاب عکس',
                      ),
                () async {
                  Navigator.pop(sheetContext);
                  await importQr(context, controller);
                },
              ),
              _Tile(
                Icons.file_open_outlined,
                t('Choose a file', 'انتخاب فایل'),
                'OpenVPN · WireGuard · V2Ray',
                () async {
                  Navigator.pop(sheetContext);
                  await importFile(context, controller);
                },
              ),
              ExpansionTile(
                leading: const Icon(Icons.tune_rounded),
                title: Text(t('More options', 'روش‌های دیگر')),
                children: [
                  ListTile(
                    leading: const Icon(Icons.link),
                    title: Text(t('Subscription link', 'لینک اشتراک')),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      showSubscriptionDialog(context, controller);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.edit_note),
                    title: Text(t('Manual configuration', 'ورود دستی')),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      showManualDialog(context, controller);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.vpn_key_outlined),
                    title: Text(t('Server address', 'آدرس سرور')),
                    subtitle: const Text('SSTP · L2TP/IPsec · IKEv2'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      showServerAddress(context, controller);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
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
      leading: ItemSymbol(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

Future<void> importClipboard(
  BuildContext context,
  PVController controller,
) async {
  try {
    final value = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!context.mounted) return;
    if (value.trim().isEmpty) {
      _error(
        context,
        const FormatException(),
        message: labelFor(
          context,
          'Copy a configuration first.',
          'اول کانفیگ یا لینک اشتراک را کپی کنید.',
        ),
      );
      return;
    }
    await importText(context, controller, value, 'clipboard');
  } catch (error) {
    if (context.mounted) _error(context, error);
  }
}

Future<void> importQr(BuildContext context, PVController controller) async {
  String? value;
  try {
    value = await readQr(context);
  } catch (error) {
    if (context.mounted) {
      _error(
        context,
        error,
        message: labelFor(
          context,
          'No readable QR code found.',
          'کد QR خوانا پیدا نشد.',
        ),
      );
    }
    return;
  }
  if (context.mounted && value != null) {
    await importText(context, controller, value, 'qr');
  }
}

Future<void> importFile(BuildContext context, PVController controller) async {
  try {
    final picked = await openFile();
    if (picked == null) return;
    final raw = await readConfiguration(picked);
    if (context.mounted) await importText(context, controller, raw, 'file');
  } catch (error) {
    if (context.mounted) {
      _error(
        context,
        error,
        message: labelFor(
          context,
          'Choose a text configuration up to 2 MB.',
          'فایل متنی تنظیمات تا ۲ مگابایت انتخاب کنید.',
        ),
      );
    }
  }
}

Future<void> importText(
  BuildContext context,
  PVController controller,
  String value,
  String source,
) async {
  try {
    final parsed = SmartImport.parse(value);
    if (parsed.subscription case final url?) {
      await showSubscriptionDialog(context, controller, initialUrl: url);
      return;
    }
    final first = parsed.items.first.protocol;
    final origin = source != 'file'
        ? source
        : first.startsWith('OpenVPN')
        ? 'file:ovpn'
        : first == 'WireGuard'
        ? 'file:conf'
        : 'file:txt';
    await controller.addRaw(parsed.text, source: origin);
    if (context.mounted) {
      final msg =
          labelFor(
                context,
                'Imported {n} · {type}',
                '{n} مورد اضافه شد · {type}',
              )
              .replaceAll('{n}', parsed.items.length.toString())
              .replaceAll('{type}', parsed.summary);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  } catch (error) {
    if (context.mounted) {
      _error(
        context,
        error,
        message: error is FormatException
            ? labelFor(
                context,
                'Unrecognized configuration. Use a full profile or an HTTPS subscription.',
                'کانفیگ شناخته نشد. فایل کامل یا لینک اشتراک HTTPS را وارد کنید.',
              )
            : labelFor(
                context,
                'Could not save this setting.',
                'ذخیرهٔ تنظیمات انجام نشد.',
              ),
      );
    }
  }
}

Future<void> showServerAddress(
  BuildContext context,
  PVController controller,
) async {
  String t(String en, String fa) => labelFor(context, en, fa);
  var address = '';
  var mode = 'sstp';
  var saving = false;
  String? error;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        scrollable: true,
        title: Text(t('Server address', 'آدرس سرور')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: mode,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: t('Connection type', 'نوع اتصال'),
              ),
              items: const [
                DropdownMenuItem(value: 'sstp', child: Text('SSTP / PPP')),
                DropdownMenuItem(
                  value: 'l2tp-ipsec',
                  child: Text('L2TP/IPsec / PPP'),
                ),
                DropdownMenuItem(value: 'ikev2', child: Text('IKEv2')),
              ],
              onChanged: saving
                  ? null
                  : (v) => update(() {
                      if (v != null) mode = v;
                    }),
            ),
            const SizedBox(height: 14),
            TextField(
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              enabled: !saving,
              onChanged: (v) => update(() {
                address = v.trim();
                error = null;
              }),
              decoration: InputDecoration(
                labelText: t('Server name or IP', 'نام یا آی‌پی سرور'),
                hintText: 'vpn.example.org',
                errorText: error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t(
                'You will be asked for credentials when you connect.',
                'نام کاربری و رمز را هنگام اتصال وارد کنید.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'انصراف')),
          ),
          FilledButton(
            onPressed: saving || address.isEmpty
                ? null
                : () async {
                    if (saving) return;
                    update(() => saving = true);
                    try {
                      if (address.length > 253 ||
                          address
                              .split('.')
                              .any(
                                (part) => !RegExp(
                                  r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$',
                                ).hasMatch(part),
                              )) {
                        throw const FormatException();
                      }
                      await controller.addRaw(
                        '$mode://$address',
                        source: 'manual',
                      );
                      if (ctx.mounted &&
                          ModalRoute.of(ctx)?.isCurrent == true) {
                        Navigator.pop(ctx);
                      }
                    } on FormatException {
                      if (ctx.mounted) {
                        update(() {
                          saving = false;
                          error = t(
                            'Enter only the server name or IP.',
                            'فقط نام یا آی‌پی سرور را وارد کنید.',
                          );
                        });
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        update(() => saving = false);
                        _error(ctx, e);
                      }
                    }
                  },
            child: Text(t('Add server', 'افزودن سرور')),
          ),
        ],
      ),
    ),
  );
}

Future<void> showManualDialog(
  BuildContext context,
  PVController controller,
) async {
  String t(String en, String fa) => labelFor(context, en, fa);
  var value = '';
  var busy = false;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(t('Manual configuration', 'ورود دستی')),
      scrollable: true,
      content: SizedBox(
        width: 540,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t(
                'Paste one server link per line.',
                'لینک هر سرور را در یک خط جداگانه وارد کنید.',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              textDirection: TextDirection.ltr,
              onChanged: (text) => value = text,
              minLines: 3,
              maxLines: 8,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              decoration: const InputDecoration(
                hintText: 'ikev2://vpn.example.org',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(t('Cancel', 'انصراف')),
        ),
        FilledButton(
          onPressed: () async {
            if (busy) return;
            busy = true;
            try {
              await controller.addRaw(value, source: 'manual');
              if (dialogContext.mounted &&
                  ModalRoute.of(dialogContext)?.isCurrent == true) {
                Navigator.pop(dialogContext);
              }
            } catch (error) {
              if (dialogContext.mounted &&
                  ModalRoute.of(dialogContext)?.isCurrent == true) {
                _error(dialogContext, error);
              }
            } finally {
              busy = false;
            }
          },
          child: Text(t('Import', 'افزودن')),
        ),
      ],
    ),
  );
}

Future<void> showSubscriptionDialog(
  BuildContext context,
  PVController controller, {
  String initialUrl = '',
}) async {
  String t(String en, String fa) => labelFor(context, en, fa);
  var value = initialUrl;
  var busy = false;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, update) => AlertDialog(
        scrollable: true,
        title: Text(t('Subscription link', 'لینک اشتراک')),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t(
                  'Enter the HTTPS link from your provider. You can review the servers before saving.',
                  'لینک اشتراک را وارد کنید. پیش از ذخیره می‌توانید سرورها را ببینید.',
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                textDirection: TextDirection.ltr,
                initialValue: initialUrl,
                readOnly: busy,
                onChanged: (text) => value = text,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.link),
                  hintText: 'https://...',
                ),
              ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(t('Cancel', 'انصراف')),
          ),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    if (busy) return;
                    update(() => busy = true);
                    try {
                      final uri = Uri.tryParse(value.trim());
                      if (uri == null) {
                        throw const FormatException('Invalid URL.');
                      }
                      final body = await fetchSubscription(uri);
                      final incoming = PVController.detector.detectMany(
                        body,
                        sourceType: 'subscription-import',
                      );
                      final counts = <String, int>{};
                      var unavailable = 0;
                      for (final item in incoming) {
                        counts.update(
                          item.protocol,
                          (n) => n + 1,
                          ifAbsent: () => 1,
                        );
                        if (controller.hasEngine(item.toProfile()) == false) {
                          unavailable++;
                        }
                      }
                      if (!dialogContext.mounted ||
                          ModalRoute.of(dialogContext)?.isCurrent != true) {
                        return;
                      }
                      final approved = await showDialog<bool>(
                        context: dialogContext,
                        builder: (preview) => AlertDialog(
                          scrollable: true,
                          title: Text(
                            t(
                              'Import {n} servers?',
                              '{n} سرور اضافه شود؟',
                            ).replaceAll('{n}', incoming.length.toString()),
                          ),
                          content: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  uri.host,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const Divider(),
                                for (final entry in counts.entries)
                                  Text('${entry.key}  ×  ${entry.value}'),
                                if (unavailable > 0)
                                  Text(
                                    t(
                                      '{n} can only be saved on this device.',
                                      '{n} مورد روی این دستگاه فقط ذخیره می‌شود.',
                                    ).replaceAll('{n}', unavailable.toString()),
                                  ),
                                const SizedBox(height: 12),
                                Text(
                                  t(
                                    'Existing servers stay saved. The VPN will not start automatically.',
                                    'سرورهای قبلی باقی می‌مانند. اتصال خودکار شروع نمی‌شود.',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(preview, false),
                              child: Text(t('Cancel', 'انصراف')),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(preview, true),
                              child: Text(t('Save servers', 'ذخیرهٔ سرورها')),
                            ),
                          ],
                        ),
                      );
                      if (approved != true ||
                          !dialogContext.mounted ||
                          ModalRoute.of(dialogContext)?.isCurrent != true) {
                        return;
                      }
                      await controller.addRaw(
                        body,
                        source: 'subscription-import',
                      );
                      if (dialogContext.mounted &&
                          ModalRoute.of(dialogContext)?.isCurrent == true) {
                        Navigator.pop(dialogContext);
                      }
                    } catch (error) {
                      if (dialogContext.mounted &&
                          ModalRoute.of(dialogContext)?.isCurrent == true) {
                        _error(dialogContext, error);
                      }
                    } finally {
                      if (dialogContext.mounted) update(() => busy = false);
                    }
                  },
            child: Text(t('Preview', 'مشاهدهٔ سرورها')),
          ),
        ],
      ),
    ),
  );
}

void _error(BuildContext context, Object error, {String? message}) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(labelFor(context, 'Could not add server', 'سرور اضافه نشد')),
      content: Text(
        message ??
            (error is FormatException
                ? labelFor(
                    context,
                    'Check the link or file with your provider.',
                    'لینک یا فایل کامل نیست. آن را دوباره از سرویس‌دهنده بگیرید.',
                  )
                : labelFor(
                    context,
                    'Check the HTTPS link, internet access and device settings.',
                    'لینک معتبر HTTPS، دسترسی به اینترنت و تنظیمات دستگاه را بررسی کنید.',
                  )),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(labelFor(context, 'OK', 'متوجه شدم')),
        ),
      ],
    ),
  );
}
