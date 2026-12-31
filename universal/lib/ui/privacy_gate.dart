import 'package:flutter/material.dart';
import 'brand_mark.dart';

/// Rendered before profile access, billing initialization or VPN permission.
class PrivacyGate extends StatefulWidget {
  const PrivacyGate({super.key, required this.child, required this.accept});
  final Widget child;
  final Future<void> Function() accept;
  @override
  State<PrivacyGate> createState() => _PrivacyGateState();
}

class _PrivacyGateState extends State<PrivacyGate> {
  bool accepted = false, declined = false, saving = false, error = false;
  @override
  Widget build(BuildContext context) {
    if (accepted) return widget.child;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: BrandMark(size: 104)),
                  const SizedBox(height: 18),
                  Text(
                    'PVNetwork',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 18),
                  if (declined) ...[
                    const Text('VPN and purchases are off. You can review this notice at any time.'),
                    TextButton(
                      onPressed: () => setState(() => declined = false),
                      child: const Text('Review privacy notice'),
                    ),
                  ] else ...[
                    const Text(
                      'قبل از اتصال',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'برای اتصال، برنامه با مجوز سیستم ترافیک و درخواست‌های DNS را از سرور انتخابی عبور می‌دهد. سرویس‌دهنده می‌تواند IP، زمان اتصال و مقصدها را ببیند. فقط به سروری که به آن اعتماد دارید وصل شوید.\n\nکانفیگ و کلیدها در حافظهٔ امن دستگاه ذخیره می‌شوند. ورود اشتراک، لینک را برای دریافت سرورها به همان میزبان می‌فرستد. اگر آزمون تأخیر Xray را فعال کنید، برنامه از مسیر تونل به گوگل درخواست می‌فرستد. برای خرید، شناسهٔ محصول و رسید فروشگاه جهت اعتبارسنجی به پی‌وی‌نتورک ارسال می‌شود. از ترافیک شما برای تبلیغات استفاده نمی‌کنیم.',
                      textDirection: TextDirection.rtl,
                    ),
                    const Divider(height: 28),
                    const Text('در نسخه‌های دارای فروشگاه، کد خصوصی ورود فقط برای احراز هویت به پی‌وی‌نتورک ارسال می‌شود. خروج از حساب، کد ورود را از این دستگاه حذف می‌کند. اتصال‌های ذخیره‌شده را می‌توانید جداگانه حذف کنید.', textDirection: TextDirection.rtl),
                    const SizedBox(height: 8),
                    const Text('In store-enabled builds, your private sign-in code is sent to PVNetwork to authenticate your account. Signing out removes the code from this device. Saved connections can be removed separately.'),
                    const Text(
                      'VPN access and privacy',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'PVNetwork uses Android VpnService or your system VPN to route traffic and DNS through your selected server. Its operator can see your IP, connection times and destinations. Choose a trusted server.\n\nProfiles and keys use secure device storage. Subscription downloads contact the URL you enter. Optional Xray latency checks contact Google through the tunnel only when enabled. Purchases send your product ID and store receipt to PVNetwork for verification. Traffic is never used for advertising.',
                    ),
                    const SizedBox(height: 18),
                    if (error) const Text('Could not access secure storage. Please retry.'),
                    FilledButton(
                      onPressed: saving
                          ? null
                          : () async {
                              setState(() => saving = true);
                              try {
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
                            },
                      child: const Text('موافقم  •  Agree and continue'),
                    ),
                    TextButton(
                      onPressed: saving ? null : () => setState(() => declined = true),
                      child: const Text('نمی‌پذیرم  •  Decline'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
