import 'package:flutter/material.dart';
import '../controller.dart';
import '../core/model/pv_profile.dart';
import 'add_connection.dart';
import 'page_frame.dart';

class ConnectionsPage extends StatefulWidget {
  const ConnectionsPage({super.key, required this.controller, this.onPicked});
  final PVController controller;
  final VoidCallback? onPicked;
  @override
  State<ConnectionsPage> createState() => _ConnectionsPageState();
}

class _ConnectionsPageState extends State<ConnectionsPage> {
  String filter = '';
  bool working = false;
  String t(String en, String fa) => labelFor(context, en, fa);
  Future<void> change(PVProfile p, {bool remove = false, bool forget = false}) async {
    final c = widget.controller;
    if (working || c.isBusy) return;
    final active = c.activeAdapter != null;
    final switches = active && p.id != c.selectedId && !remove && !forget;
    if (remove || switches) {
      final label = remove
          ? t('Delete server?', 'سرور حذف شود؟')
          : t('Switch servers?', 'سرور عوض شود؟');
      final detail = switches
          ? t(
              'The current VPN will disconnect before the new one starts.',
              'اتصال فعلی قطع می‌شود و برنامه به سرور جدید وصل می‌شود.',
            )
          : active && c.selectedId == p.id
          ? t(
              'This will disconnect and remove the server from this device.',
              'اتصال قطع و این سرور از دستگاه حذف می‌شود.',
            )
          : t(
              'The saved server will be removed from this device.',
              'این سرور از دستگاه حذف می‌شود.',
            );
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(label),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.name, style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 10),
                Text(detail),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('Cancel', 'انصراف')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: remove
                  ? FilledButton.styleFrom(
                      backgroundColor: Theme.of(ctx).colorScheme.error,
                      foregroundColor: Theme.of(ctx).colorScheme.onError,
                    )
                  : null,
              child: Text(
                remove ? t('Delete', 'حذف') : t('Switch', 'تغییر سرور'),
              ),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || c.isBusy) return;
    }
    setState(() => working = true);
    try {
      if (forget) {
        await c.repository.forgetOpenVpnLogin(p.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(t('Saved login cleared', 'اطلاعات ورود ذخیره‌شده پاک شد')),
          ));
        }
        return;
      } else if (remove) {
        await c.remove(p.id);
      } else {
        await c.switchProfile(p.id);
      }
      if (!mounted) return;
      if (remove
          ? c.profiles.any((item) => item.id == p.id)
          : c.selectedId != p.id) {
        throw StateError('Server change failed');
      }
      if (!remove) widget.onPicked?.call();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Could not change the server. Check your connection and try again.',
                'تغییر انجام نشد. وضعیت اتصال را بررسی و دوباره تلاش کنید.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final empty = c.profiles.isEmpty;
        final items = c.profiles.where(
          (p) =>
              c.profiles.length < 5 ||
              '${p.name} ${p.protocol}'.toLowerCase().contains(filter),
        );
        return PageFrame(
          title: t('Servers', 'سرورها'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (empty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 26, 12, 26),
                  child: Column(
                    children: [
                      const ItemSymbol(Icons.dns_outlined),
                      const SizedBox(height: 20),
                      Text(
                        t('No saved servers', 'هنوز سروری ندارید'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        t(
                          'Add a link or file from your VPN provider.',
                          'لینک یا فایلی را که از سرویس‌دهنده گرفته‌اید وارد کنید.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              FilledButton.icon(
                key: const ValueKey('add-server'),
                onPressed: working ? null : () => showAddConnection(context, c),
                icon: const Icon(Icons.add_rounded, size: 26),
                label: Text(t('Add a server', 'افزودن سرور')),
              ),
              const SizedBox(height: 16),
              if (c.profiles.length >= 5) ...[
                TextField(
                  onChanged: (value) =>
                      setState(() => filter = value.toLowerCase().trim()),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: t('Search servers', 'جست‌وجوی سرور'),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (!empty && items.isEmpty)
                Text(t('No matching servers', 'سروری با این نام پیدا نشد.')),
              if (working) const LinearProgressIndicator(),
              for (final p in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            selected: c.selectedId == p.id,
                            button: true,
                            child: InkWell(
                              onTap: c.isBusy || working
                                  ? null
                                  : () => change(p),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                  horizontal: 12,
                                ),
                                child: Row(
                                  children: [
                                    ItemSymbol(
                                      p.id == c.selectedId
                                          ? Icons.check_rounded
                                          : Icons.public_rounded,
                                      active: p.id == c.selectedId,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.name,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          Text(
                                            c.hasEngine(p) == false
                                                ? t(
                                                    'Unavailable on this device',
                                                    'روی این دستگاه قابل اتصال نیست',
                                                  )
                                                : p.protocol,
                                            style: TextStyle(
                                              fontSize: 15,
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: t('Server options', 'گزینه‌های سرور'),
                          enabled: !working && !c.isBusy,
                          onSelected: (v) => change(p, remove: v == 'delete', forget: v == 'forget'),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'use',
                              child: Text(t('Choose', 'انتخاب')),
                            ),
                            if (p.engineRequirements['engine'] == 'openvpn')
                              PopupMenuItem(
                                value: 'forget',
                                child: Text(t('Forget saved login', 'پاک کردن اطلاعات ورود')),
                              ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                t('Delete', 'حذف'),
                                style: TextStyle(
                                  color: theme.colorScheme.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
