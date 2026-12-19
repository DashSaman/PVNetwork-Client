import 'package:flutter/material.dart';
import '../controller.dart';
import 'page_frame.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});
  final PVController controller;

  @override
  Widget build(BuildContext context) {
    String t(String en, String fa) => labelFor(context, en, fa);
    Future<void> save({String? language, String? theme, bool? probes}) async {
      try {
        await controller.updatePreferences(language: language, theme: theme, probes: probes);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t('Could not save this setting.', 'ذخیرهٔ تنظیمات انجام نشد.'))),
          );
        }
      }
    }

    Widget choice(String value, Map<String, String> labels, void Function(String?) changed) =>
        DropdownButton<String>(
          value: value,
          underline: const SizedBox.shrink(),
          items: [
            for (final option in labels.entries)
              DropdownMenuItem(value: option.key, child: Text(option.value)),
          ],
          onChanged: changed,
        );
    return ValueListenableBuilder(
      valueListenable: controller.preferences,
      builder: (context, prefs, _) => PageFrame(
        title: t('Settings', 'تنظیمات'),
        child: Column(
          children: [
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.language),
                    title: Text(t('Navigation language', 'زبان منوها')),
                    trailing: choice(prefs.language, {
                      'system': t('System', 'سیستم'),
                      'en': 'English',
                      'fa': 'فارسی',
                    }, (v) => save(language: v)),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.contrast),
                    title: Text(t('Theme', 'ظاهر')),
                    trailing: choice(prefs.theme, {
                      'system': t('System', 'سیستم'),
                      'dark': t('Dark', 'تیره'),
                      'light': t('Light', 'روشن'),
                    }, (v) => save(theme: v)),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    value: prefs.probes,
                    onChanged: (v) => save(probes: v),
                    title: Text(t('Measure Xray latency', 'اندازه‌گیری تأخیر Xray')),
                    subtitle: Text(
                      t(
                        'While connected, make an HTTPS request to Google through the tunnel at most once every 30 seconds.',
                        'هنگام اتصال، حداکثر هر ۳۰ ثانیه یک درخواست HTTPS از داخل تونل برای گوگل ارسال می‌شود.',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.fact_check_outlined),
                    title: Text(t('Check VPN engines', 'بررسی موتورهای اتصال')),
                    subtitle: Text(
                      t(
                        'Checks local components without connecting.',
                        'اجزای نصب‌شده را بدون ایجاد اتصال بررسی می‌کند.',
                      ),
                    ),
                    onTap: () async {
                      await controller.checkEngines();
                      if (!context.mounted) return;
                      await showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(t('On this device', 'روی این دستگاه')),
                          content: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final engine in controller.registry.all)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(engine.id),
                                    subtitle: Text(
                                      controller.protocolsFor(engine.id).isEmpty
                                          ? t('Unavailable', 'غیرفعال')
                                          : controller.protocolsFor(engine.id).join(' · '),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Close', 'بستن'))),
                          ],
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(t('About and licenses', 'درباره و مجوزها')),
                    subtitle: const Text('PVNetwork 0.3.0 • Development'),
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'PVNetwork',
                      applicationVersion: '0.3.0 (30)',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
