import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../controller.dart';
import '../core/engine/openvpn_adapter.dart';
import 'add_connection.dart';
import 'brand_mark.dart';
import 'page_frame.dart';

String? _openVpnMessage(BuildContext context, OpenVpnIssue? issue) {
  String t(String en, String fa) => labelFor(context, en, fa);
  return switch (issue) {
    OpenVpnIssue.login => t('Login rejected. Check your username and password.', 'ورود رد شد. نام کاربری و گذرواژه را بررسی کنید.'),
    OpenVpnIssue.permission => t('Allow the VPN connection and try again.', 'مجوز اتصال VPN را بدهید و دوباره تلاش کنید.'),
    OpenVpnIssue.network => t('Server unreachable. Check your network and server port.', 'سرور در دسترس نیست. اینترنت و پورت سرور را بررسی کنید.'),
    OpenVpnIssue.certificate => t('Certificate verification failed. Check the date and profile.', 'گواهی تأیید نشد. تاریخ دستگاه و فایل تنظیمات را بررسی کنید.'),
    OpenVpnIssue.write => t('Connected, but the login could not be saved.', 'متصل شدید، اما اطلاعات ورود ذخیره نشد.'),
    null => null,
  };
}

/// The illustration is decorative. All connection feedback comes from
/// the controller and remains visible as text with large fonts or no color.
class Valley extends StatelessWidget {
  const Valley({super.key, required this.sky});
  final Color sky;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Image.asset(
              'lib/assets/brand/valley.png',
              fit: BoxFit.cover,
              alignment: const Alignment(0, -.17),
              filterQuality: FilterQuality.medium,
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0x8c181511)
                  : null,
              colorBlendMode: BlendMode.srcATop,
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [sky, sky.withValues(alpha: 0)],
                  stops: const [0, .19],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.openConnections,
    this.openPlans,
  });
  final PVController controller;
  final VoidCallback openConnections;
  final VoidCallback? openPlans;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final c = controller;
      final p = c.selected;
      final state = c.linkState;
      final connected = state == PVLinkState.connected;
      final stopping = state == PVLinkState.disconnecting;
      final failed = state == PVLinkState.error;
      final needsStop = failed && c.activeAdapter != null;
      final unavailable =
          p != null &&
          c.hasEngine(p) == false &&
          !connected &&
          !c.isBusy &&
          !needsStop;
      final theme = Theme.of(context);
      final dark = theme.brightness == Brightness.dark;
      final colors = theme.colorScheme;
      final sky = Color(dark ? 0xff30281e : 0xfffff2d7);
      final startSky = Color(dark ? 0xff121215 : 0xfffffaf1);
      final accent = Color(dark ? 0xff72e8c2 : 0xff00684f);
      String t(String en, String fa) => labelFor(context, en, fa);
      final status = switch (state) {
        PVLinkState.connected => t('Connected', 'وصل هستید'),
        PVLinkState.connecting => t('Connecting…', 'در حال اتصال…'),
        PVLinkState.disconnecting => t('Disconnecting…', 'در حال قطع اتصال…'),
        PVLinkState.error =>
          needsStop
              ? t('Check connection', 'وضعیت اتصال نامشخص است')
              : t('Couldn’t connect', 'اتصال برقرار نشد'),
        PVLinkState.disconnected => t('Not connected', 'وصل نیستید'),
      };
      final tip = switch (state) {
        PVLinkState.connected => t('Your VPN is on.', 'اتصال VPN برقرار است.'),
        PVLinkState.connecting => t(
          'You can cancel at any time.',
          'می‌توانید اتصال را لغو کنید.',
        ),
        PVLinkState.disconnecting => t(
          'Please wait a moment.',
          'کمی صبر کنید.',
        ),
        PVLinkState.error =>
          needsStop
              ? t(
                  'Try disconnecting again.',
                  'دوباره دکمهٔ قطع اتصال را بزنید.',
                )
              : _openVpnMessage(context, c.openVpnIssue) ?? t(
                  'Check your internet or choose another server.',
                  'اینترنت را بررسی کنید یا سرور دیگری انتخاب کنید.',
                ),
        PVLinkState.disconnected =>
          p == null
              ? t(
                  'Add a server to get started.',
                  'برای شروع، یک سرور اضافه کنید.',
                )
              : unavailable
              ? t(
                  'Choose a server supported by this device.',
                  'این سرور روی دستگاه شما پشتیبانی نمی‌شود.',
                )
              : t(
                  'Tap Connect when you’re ready.',
                  'برای شروع، دکمهٔ اتصال را بزنید.',
                ),
      };
      final action = switch (state) {
        PVLinkState.connected => t('Disconnect', 'قطع اتصال'),
        PVLinkState.connecting => t('Cancel', 'لغو اتصال'),
        PVLinkState.disconnecting => t('Disconnecting…', 'در حال قطع اتصال…'),
        _ =>
          needsStop
              ? t('Retry disconnect', 'دوباره قطع کن')
              : p == null
              ? t('Add a server', 'افزودن سرور')
              : unavailable
              ? t('Choose another server', 'انتخاب سرور دیگر')
              : failed
              ? t('Try again', 'تلاش دوباره')
              : t('Connect', 'اتصال'),
      };
      void toggle() {
        if (stopping) return;
        if (c.activeAdapter != null ||
            connected ||
            state == PVLinkState.connecting) {
          c.disconnect();
        } else if (p == null) {
          showAddConnection(context, c);
        } else if (unavailable) {
          openConnections();
        } else {
          c.connect();
        }
      }

      final headline = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            liveRegion: true,
            header: true,
            child: Text(
              status,
              key: const ValueKey('connection-status'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 32,
                height: 1.45,
                fontWeight: FontWeight.w800,
                color: connected
                    ? accent
                    : failed
                    ? colors.error
                    : colors.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 4),
          if (connected && !_compactMetrics(context))
            _QualityBar(controller: c)
          else
            Text(
              tip,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 17,
                height: 1.65,
              ),
            ),
        ],
      );
      final help = IconButton.filledTonal(
        tooltip: t('How to connect', 'راهنمای اتصال'),
        onPressed: () => _help(context),
        style: IconButton.styleFrom(
          backgroundColor: colors.surface.withValues(alpha: .86),
          foregroundColor: colors.onSurface,
          minimumSize: const Size(48, 48),
        ),
        icon: const Icon(Icons.help_outline_rounded, size: 26),
      );
      final largeText = MediaQuery.textScalerOf(context).scale(16) > 20.8;
      final panel = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (p != null) ...[
            Material(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                key: const ValueKey('change-server'),
                onTap: c.isBusy ? null : openConnections,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      if (!largeText)
                        ItemSymbol(
                          connected
                              ? Icons.verified_user_rounded
                              : Icons.public_rounded,
                        ),
                      if (!largeText) const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!largeText || unavailable)
                              Text(
                                unavailable
                                    ? t('Unavailable', 'پشتیبانی نمی‌شود')
                                    : t('Selected server', 'سرور انتخابی'),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            Text(
                              p.name,
                              style: theme.textTheme.titleMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colors.onSurfaceVariant,
                        size: 27,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          FilledButton(
            key: const ValueKey('main-action'),
            onPressed: stopping ? null : toggle,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(80),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              foregroundColor: connected
                  ? (dark ? const Color(0xff112921) : Colors.white)
                  : const Color(0xff211b10),
              backgroundColor: connected
                  ? (dark ? const Color(0xff81e6c6) : const Color(0xff006a54))
                  : const Color(0xfff0b840),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(21),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  c.isBusy
                      ? Icons.close_rounded
                      : p == null
                      ? Icons.add_rounded
                      : unavailable
                      ? Icons.dns_outlined
                      : Icons.power_settings_new_rounded,
                  size: 35,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      action,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (connected && _compactMetrics(context)) _QualityBar(controller: c),
          if (p == null)
            TextButton.icon(
              onPressed: () => showSubscriptionDialog(context, c),
              icon: const Icon(Icons.link_rounded, size: 25),
              label: Text(
                t('I have a subscription link', 'لینک اشتراک دارم'),
                textAlign: TextAlign.center,
              ),
            )
          else
            TextButton.icon(
              onPressed: () => _details(context),
              icon: const Icon(Icons.info_outline_rounded, size: 22),
              label: Text(
                failed
                    ? t('View error details', 'جزئیات خطا')
                    : t('Connection details', 'جزئیات اتصال'),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      );
      return LayoutBuilder(
        builder: (context, box) {
          final desktop = box.maxWidth >= 790;
          final side = MediaQuery.sizeOf(context).width >= 920;
          if (desktop) {
            return ColoredBox(
              color: colors.surface,
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  Expanded(
                    flex: 11,
                    child: ColoredBox(
                      color: sky,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: .9,
                              widthFactor: 1,
                              child: Valley(sky: sky),
                            ),
                          ),
                          if (!side)
                            const SafeArea(
                              child: Align(
                                alignment: Alignment.topLeft,
                                child: Padding(
                                  padding: EdgeInsets.all(28),
                                  child: Wordmark(),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 10,
                    child: SafeArea(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(30, 18, 30, 24),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 430),
                            child: Column(
                              children: [
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: help,
                                ),
                                const SizedBox(height: 28),
                                headline,
                                const SizedBox(height: 36),
                                panel,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final short = box.maxHeight < 620 || scale > 1.3;
          final pad = box.maxWidth < 360 ? 16.0 : 23.0;
          if (scale > 1.3 || box.maxHeight < 465) {
            return ColoredBox(
              color: colors.surface,
              child: SafeArea(
                bottom: false,
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(pad, 8, pad, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              header: true,
                              child: FittedBox(
                                alignment: AlignmentDirectional.centerStart,
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  status,
                                  key: const ValueKey('connection-status'),
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: connected
                                        ? accent
                                        : colors.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          help,
                        ],
                      ),
                      if (failed || p == null) Text(tip),
                      const SizedBox(height: 18),
                      panel,
                    ],
                  ),
                ),
              ),
            );
          }
          final artwork = math.min(box.maxWidth * .63, short ? 155.0 : 235.0);
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [startSky, sky, sky],
                stops: const [0, .16, 1],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            pad,
                            short ? 8 : 16,
                            pad,
                            0,
                          ),
                          child: Row(
                            textDirection: TextDirection.ltr,
                            children: [
                              if (!side)
                                const Expanded(child: Wordmark())
                              else
                                const Spacer(),
                              help,
                            ],
                          ),
                        ),
                        SizedBox(height: short ? 10 : 28),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: pad),
                          child: headline,
                        ),
                        SizedBox(height: short ? 4 : 14),
                        Expanded(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: artwork),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Valley(sky: sky),
                                Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: colors.surface,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(26),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          color: colors.surface,
                          alignment: Alignment.center,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                pad,
                                short ? 0 : 4,
                                pad,
                                short ? 8 : 14,
                              ),
                              child: panel,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  void _help(BuildContext context) {
    String t(String en, String fa) => labelFor(context, en, fa);
    final steps = [
      t(
        'Copy the link your VPN provider sent you, or save the file.',
        'لینک سرویس خود را کپی کنید یا فایل آن را در دستگاه ذخیره کنید.',
      ),
      t(
        'Choose Add a server. Select the link or file option.',
        '«افزودن سرور» را بزنید و لینک یا فایل خود را وارد کنید.',
      ),
      t(
        'Choose your server, tap Connect and approve the system VPN request.',
        'سرور را انتخاب کنید، «اتصال» را بزنید و درخواست VPN دستگاه را تأیید کنید.',
      ),
      t(
        'To stop, return here and tap Disconnect.',
        'برای پایان کار، همین‌جا «قطع اتصال» را بزنید.',
      ),
    ];
    showPane(context, t('How to connect', 'چطور وصل شوم؟'), [
      for (int i = 0; i < steps.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 17,
                child: Text(
                  Directionality.of(context) == TextDirection.rtl
                      ? '۱۲۳۴'[i]
                      : '${i + 1}',
                ),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(steps[i])),
            ],
          ),
        ),
      if (openPlans != null)
        Builder(
          builder: (ctx) => TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              openPlans!();
            },
            child: Text(t('My subscription', 'اشتراک من')),
          ),
        ),
    ]);
  }

  void _details(BuildContext context) {
    String t(String en, String fa) => labelFor(context, en, fa);
    final c = controller, p = c.selected, stats = c.stats;
    final verified =
        c.linkState == PVLinkState.connected && (stats?.latencyMs ?? -1) >= 0;
    final values = [
      if (c.lastError != null) (t('Error', 'پیام فنی'), _openVpnMessage(context, c.openVpnIssue) ?? c.lastError!),
      if (p?.endpoint != null) (t('Server', 'نشانی سرور'), p!.endpoint!),
      if (p != null)
        (
          t('Protocol', 'پروتکل'),
          [p.protocol, ?p.transport, ?p.security].join(' · '),
        ),
      if (c.adapterFor(p) != null)
        (t('Engine', 'موتور اتصال'), c.adapterFor(p)!.id),
      if (c.linkState == PVLinkState.connected && c.pingMs != null)
        (t('Ping', 'پینگ'), '${c.pingMs} ms'),
      if (c.linkState == PVLinkState.connected && c.jitterMs != null)
        (t('Jitter', 'جیتر'), '${c.jitterMs} ms'),
      (
        t('HTTPS check', 'بررسی ارتباط HTTPS'),
        (verified || (c.linkState == PVLinkState.connected && c.pingMs != null))
            ? t('Passed', 'موفق')
            : t('Not verified', 'تأیید نشده'),
      ),
      if (stats != null)
        (t('Download', 'دریافت'), humanBytes(stats.downloadBytes)),
      if (stats != null) (t('Upload', 'ارسال'), humanBytes(stats.uploadBytes)),
    ];
    showPane(context, t('Connection details', 'جزئیات اتصال'), [
      for (final item in values)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(item.$1),
          subtitle: Text(item.$2),
        ),
    ]);
  }
}

bool _compactMetrics(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 20.8 ||
    MediaQuery.sizeOf(context).height < 600;

class _QualityBar extends StatelessWidget {
  const _QualityBar({required this.controller});
  final PVController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    String t(String en, String fa) => labelFor(context, en, fa);
    final colors = Theme.of(context).colorScheme;
    Widget metric(String name, int? ms) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
        ),
        Text(
          ms == null ? '—' : '$ms ms',
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 19,
            color: colors.onSurface,
          ),
        ),
      ],
    );
    Future<void> run() async {
      final current = c.selectedId;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(t('Connection test', 'تست اتصال')),
          content: Text(
            t(
              'Measure response time and variation with four HTTPS requests to Google over the current connection.',
              'برای اندازه‌گیری پینگ و جیتر، چهار درخواست HTTPS با اتصال فعلی به گوگل فرستاده می‌شود.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('Cancel', 'انصراف')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('Test', 'تست')),
            ),
          ],
        ),
      );
      if (context.mounted && confirmed == true && c.selectedId == current) {
        await c.checkQuality();
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (c.openVpnIssue == OpenVpnIssue.write)
          Text(_openVpnMessage(context, c.openVpnIssue)!, textAlign: TextAlign.center),
        Wrap(
          spacing: 24,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            metric(t('Ping', 'پینگ'), c.pingMs),
            metric(t('Jitter', 'جیتر'), c.jitterMs),
            TextButton.icon(
              key: const ValueKey('check-quality'),
              style: TextButton.styleFrom(
                minimumSize: const Size(70, 48),
                backgroundColor: colors.surface.withValues(alpha: .83),
              ),
              onPressed: c.measuring ? null : run,
              icon: c.measuring
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.speed_rounded),
              label: Text(t('Test', 'تست')),
            ),
          ],
        ),
        if (c.qualityFailed)
          Text(
            t('No response. Try again.', 'پاسخی دریافت نشد. دوباره تلاش کنید.'),
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}

String humanBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(value >= 100 ? 0 : 1)} ${units[unit]}';
}
