import 'package:flutter/material.dart';
import 'brand_mark.dart';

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
  bool? localPersian;
  Future<void> proceed() async {
    if (saving) return;
    setState(() {
      saving = true;
      error = false;
    });
    try {
      if (localPersian != null) {
        await widget.onLanguage?.call(localPersian! ? 'fa' : 'en');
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
    final fa = localPersian ?? Directionality.of(context) == TextDirection.rtl;
    String t(String en, String persian) => fa ? persian : en;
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
      textDirection: fa ? TextDirection.rtl : TextDirection.ltr,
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
                        TextButton(
                          onPressed: saving
                              ? null
                              : () => setState(() => localPersian = !fa),
                          child: Text(
                            t('فارسی', 'English'),
                            textDirection: fa
                                ? TextDirection.ltr
                                : TextDirection.rtl,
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
                          'With your permission, Android VpnService or your system VPN routes traffic and DNS through your chosen server. The provider may see your IP, connection times and destinations. Use a provider you trust. We don’t use traffic for ads.',
                          'با اجازهٔ شما، سرویس VPN دستگاه، ترافیک و درخواست‌های DNS را از سرور انتخابی عبور می‌دهد. سرویس‌دهنده ممکن است IP، زمان اتصال و مقصدها را ببیند. تنها به سروری که به آن اعتماد دارید وصل شوید. از ترافیک شما برای تبلیغات استفاده نمی‌کنیم.',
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
