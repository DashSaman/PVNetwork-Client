import 'package:flutter/material.dart';
import '../controller.dart';
import 'page_frame.dart';
import 'messages.dart';
import 'route_editor.dart';

// Checked against pubspec.yaml by openvpn_reconnect_test.dart on every host.
const appBuild = '0.8.3 (39)';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});
  final PVController controller;

  @override
  Widget build(BuildContext context) {
    String t(String en, String fa) => labelFor(context, en, fa);
    Future<void> save({
      String? language,
      String? theme,
      bool? probes,
      String? region,
    }) async {
      try {
        await controller.updatePreferences(
          language: language,
          theme: theme,
          probes: probes,
          region: region,
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                t('Could not save this setting.', 'ذخیرهٔ تنظیمات انجام نشد.'),
              ),
            ),
          );
        }
      }
    }

    Widget choice(
      IconData icon,
      String name,
      String value,
      Map<String, String> labels,
      void Function(String) changed, {
      bool routing = false,
    }) => ListTile(
      leading: Icon(icon),
      title: Text(name),
      subtitle: Text(labels[value] ?? ''),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () async {
        final picked = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, style: Theme.of(ctx).textTheme.titleLarge),
                  if (routing)
                    ListTile(
                      key: const ValueKey('custom-routes'),
                      leading: const Icon(Icons.add_road_rounded),
                      title: Text(t('Custom routes', 'مسیرهای دلخواه')),
                      subtitle: Text(
                        t('IP address or domain', 'آی‌پی یا دامنه'),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.pop(ctx, 'custom'),
                    ),
                  for (final entry in labels.entries)
                    ListTile(
                      title: Text(entry.value),
                      selected: entry.key == value,
                      trailing: entry.key == value
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.pop(ctx, entry.key),
                    ),
                ],
              ),
            ),
          ),
        );
        if (picked == null || !context.mounted) return;
        if (routing && picked == 'custom') {
          await editRoutes(context, controller);
        } else {
          changed(picked);
        }
      },
    );
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => ValueListenableBuilder(
        valueListenable: controller.preferences,
        builder: (context, prefs, _) => PageFrame(
          title: t('Settings', 'تنظیمات'),
          child: Column(
            children: [
              Card(
                child: Column(
                  children: [
                    choice(
                      Icons.language,
                      t('Language', 'زبان برنامه'),
                      prefs.language,
                      {'system': t('System', 'سیستم'), ...languageNames},
                      (v) => save(language: v),
                    ),
                    const Divider(height: 1),
                    choice(
                      Icons.alt_route_rounded,
                      t('Internet routing', 'مسیر اینترنت'),
                      prefs.region,
                      {
                        'off': controller.routes.any((r) => r.direct)
                            ? t(
                                'Only custom exceptions',
                                'فقط استثناهای دلخواه',
                              )
                            : t(
                                'All internet through VPN',
                                'همهٔ اینترنت از VPN',
                              ),
                        'IR': t('Iran directly', 'اینترنت ایران مستقیم'),
                        'IQ': t('Iraq directly', 'اینترنت عراق مستقیم'),
                        'CN': t('China directly', 'اینترنت چین مستقیم'),
                        'RU': t('Russia directly', 'اینترنت روسیه مستقیم'),
                      },
                      (v) => save(region: v),
                      routing: true,
                    ),
                    ListTile(
                      leading: const Icon(Icons.rule_rounded),
                      title: Text(t('Custom routes', 'مسیرهای دلخواه')),
                      subtitle: Text(
                        '${t('IP address or domain', 'آی‌پی یا دامنه')}  ·  ${controller.routes.length}',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => editRoutes(context, controller),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        0,
                        16,
                        14,
                      ),
                      child: Text(
                        t(
                          'From the next Xray connection, local domains and IP ranges for the selected country bypass the VPN. These sites see your real IP. Country lists are approximate. Other traffic stays in the VPN. WireGuard and other engines are unchanged.',
                          'از اتصال بعدی با Xray، دامنه‌ها و نشانی‌های کشور انتخابی مستقیم باز می‌شوند و IP واقعی شما را می‌بینند. فهرست کشورها تقریبی است. بقیهٔ اینترنت از VPN می‌گذرد. وایرگارد و سایر موتورها تغییری نمی‌کنند.',
                        ),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    const Divider(height: 1),
                    choice(
                      Icons.contrast,
                      t('Appearance', 'ظاهر برنامه'),
                      prefs.theme,
                      {
                        'system': t('System', 'سیستم'),
                        'dark': t('Dark', 'تیره'),
                        'light': t('Light', 'روشن'),
                      },
                      (v) => save(theme: v),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      value: prefs.probes,
                      onChanged: (v) => save(probes: v),
                      title: Text(t('Check response time', 'بررسی زمان پاسخ')),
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
                      title: Text(
                        t('Check VPN engines', 'بررسی موتورهای اتصال'),
                      ),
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
                                        controller
                                                .protocolsFor(engine.id)
                                                .isEmpty
                                            ? t('Unavailable', 'غیرفعال')
                                            : controller
                                                  .protocolsFor(engine.id)
                                                  .join(' · '),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: Text(t('Close', 'بستن')),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(t('About and licenses', 'درباره و مجوزها')),
                      subtitle: Text(
                        t('PVNetwork {version} • Testing', 'پی‌وی‌نتورک {version} • آزمایشی')
                            .replaceAll('{version}', '\u2066$appBuild\u2069'),
                      ),
                      onTap: () => showLicensePage(
                        context: context,
                        applicationName: 'PVNetwork',
                        applicationVersion: appBuild,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
