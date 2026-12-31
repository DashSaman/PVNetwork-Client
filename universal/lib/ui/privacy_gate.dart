import 'package:flutter/material.dart';
import 'brand_mark.dart';
import 'messages.dart';

/// No profile access, billing or VPN permission until explicit consent.
/// The language selector is local until the user accepts.
class PrivacyGate extends StatefulWidget {
  const PrivacyGate({
    super.key,
    required this.child,
    required this.accept,
    this.onLanguage,
  });
  final Widget child;
  final Future<void> Function() accept;
  final Future<void> Function(String)? onLanguage;
  @override
  State<PrivacyGate> createState() => _PrivacyGateState();
}

class _PrivacyGateState extends State<PrivacyGate> {
  bool accepted = false, declined = false, saving = false, error = false;
  String? localLanguage;
  Future<void> proceed() async {
    if (saving) return;
    setState(() {
      saving = true;
      error = false;
    });
    try {
      if (localLanguage != null) {
        await widget.onLanguage?.call(localLanguage!);
      }
      await widget.accept();
      if (mounted) setState(() => accepted = true);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (accepted) return widget.child;
    final language = localLanguage ?? appLanguage(context);
    final rtl = language == 'fa' || language == 'ar';
    String t(String en, String persian) => translated(language, en, persian);
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    Widget point(IconData icon, String name, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(icon, color: s.primary, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: TextStyle(height: 1.6, color: s.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: s.surface,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(23, 16, 23, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        const Expanded(child: Wordmark()),
                        PopupMenuButton<String>(
                          key: const ValueKey('first-language'),
                          enabled: !saving,
                          tooltip: t('Language', 'زبان برنامه'),
                          initialValue: language,
                          onSelected: (value) =>
                              setState(() => localLanguage = value),
                          itemBuilder: (_) => [
                            for (final item in languageNames.entries)
                              CheckedPopupMenuItem(
                                value: item.key,
                                checked: item.key == language,
                                child: Text(item.value),
                              ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.language_rounded),
                                const SizedBox(width: 6),
                                Text(
                                  languageNames[language]!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (declined) ...[
                      Text(
                        t(
                          'VPN and purchases are off.',
                          'اتصال و خرید غیرفعال است.',
                        ),
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () => setState(() => declined = false),
                        child: Text(
                          t('Review privacy notice', 'بازگشت به توضیحات'),
                        ),
                      ),
                    ] else ...[
                      Semantics(
                        header: true,
                        child: Text(
                          t('Before you connect', 'پیش از اتصال'),
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(height: 20),
                      point(
                        Icons.shield_outlined,
                        t('VPN access', 'اجازهٔ اتصال'),
                        t(
                          'With your permission, Android VpnService or your system VPN routes internet traffic and DNS through your server. It may see your IP, connection times and destinations. Optional direct routes expose your IP to those sites. Use a trusted provider. We don’t use traffic for ads.',
                          'با اجازهٔ شما، سرویس VPN دستگاه، اینترنت و DNS را از سرور انتخابی عبور می‌دهد. سرویس‌دهنده ممکن است IP، زمان اتصال و مقصدها را ببیند. اگر مسیر مستقیم را فعال کنید، آن سایت‌ها IP واقعی شما را می‌بینند. از سرور مطمئن استفاده کنید. از ترافیک شما برای تبلیغات استفاده نمی‌کنیم.',
                        ),
                      ),
                      point(
                        Icons.lock_outline_rounded,
                        t('Your information', 'اطلاعات شما'),
                        t(
                          'Profiles and keys use secure device storage. Opening a subscription link contacts its provider. The optional speed check contacts Google through the VPN.',
                          'مشخصات اتصال و کلیدها در حافظهٔ امن دستگاه ذخیره می‌شوند. برای دریافت اشتراک، برنامه به آدرس لینک شما درخواست می‌فرستد. بررسی اختیاری زمان پاسخ از طریق VPN به گوگل متصل می‌شود.',
                        ),
                      ),
                      point(
                        Icons.local_activity_outlined,
                        t('Optional purchases', 'خرید اختیاری'),
                        t(
                          'When enabled, PVNetwork receives your sign-in code to verify your account and the product ID and receipt to confirm payment. Signing out clears the local code. You can remove saved servers separately.',
                          'در صورت فعال بودن فروش، کد ورود برای تأیید حساب و شناسهٔ محصول و رسید برای تأیید خرید به پی‌وی‌نتورک ارسال می‌شود. با خروج از حساب، کد از دستگاه پاک می‌شود. سرورهای ذخیره‌شده را می‌توانید جداگانه حذف کنید.',
                        ),
                      ),
                      if (error)
                        Text(
                          t(
                            'Could not access secure storage. Please retry.',
                            'حافظهٔ امن در دسترس نبود. دوباره تلاش کنید.',
                          ),
                          style: TextStyle(color: s.error),
                        ),
                      FilledButton(
                        onPressed: saving ? null : proceed,
                        child: Text(
                          saving
                              ? t('Please wait…', 'کمی صبر کنید…')
                              : t(
                                  'Agree and continue',
                                  'می‌پذیرم و ادامه می‌دهم',
                                ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => setState(() => declined = true),
                        child: Text(t('Decline', 'نمی‌پذیرم')),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
