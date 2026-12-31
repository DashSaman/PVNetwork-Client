import 'package:flutter/material.dart';
import '../core/store/store_controller.dart';
import 'page_frame.dart';
import 'brand_mark.dart';
import 'add_connection.dart';

class StorePage extends StatefulWidget {
  const StorePage({super.key, required this.store});
  final StoreController store;
  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  @override
  void initState() {
    super.initState();
    widget.store.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    String t(String en, String fa) => labelFor(context, en, fa);
    return PageFrame(
      title: t('My plan', 'اشتراک من'),
      child: ListenableBuilder(
        listenable: s,
        builder: (_, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const BrandMark(size: 52),
                    const SizedBox(height: 16),
                    Text(
                      s.available
                          ? t('PVNetwork plans', 'سرویس‌های پی‌وی‌نتورک')
                          : t('Have a subscription?', 'اشتراک دارید؟'),
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.available
                          ? t(
                              'Choose a plan or restore a purchase',
                              'انتخاب سرویس و بازیابی خرید',
                            )
                          : t(
                              'Purchases are disabled in this build. Add the link from your provider without signing in.',
                              'فروش در این نسخه فعال نیست. برای استفاده از لینک اشتراک خود به حساب کاربری نیاز ندارید.',
                            ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () =>
                          showSubscriptionDialog(context, s.controller),
                      icon: const Icon(Icons.link),
                      label: Text(
                        t('Import subscription', 'افزودن لینک اشتراک'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (s.available)
                      TextButton.icon(
                        onPressed: s.busy
                            ? null
                            : s.linked
                            ? s.unlink
                            : () => _link(context),
                        icon: Icon(
                          s.linked ? Icons.logout : Icons.lock_outline,
                        ),
                        label: Text(
                          s.linked
                              ? t('Sign out', 'خروج از حساب')
                              : t(
                                  'Sign in to PVNetwork',
                                  'ورود به پی‌وی‌نتورک',
                                ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: s.controller,
              builder: (ctx, _) => Column(
                children: [
                  for (final p in s.controller.profiles.where(
                    (p) => p.sourceType == 'pvnetwork',
                  ))
                    ListTile(
                      leading: const Icon(Icons.verified_outlined),
                      title: Text(p.name),
                      subtitle: Text(p.protocol),
                    ),
                ],
              ),
            ),
            if (s.busy) const LinearProgressIndicator(),
            if (s.message != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  t(s.message!, _faMessage(s.message!)),
                  textAlign: TextAlign.center,
                ),
              ),
            for (final plan in s.products)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        plan.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(plan.description),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: s.busy ? null : () => s.purchase(plan),
                        child: Text("${t('Buy', 'خرید')} • ${plan.price}"),
                      ),
                    ],
                  ),
                ),
              ),
            for (final id in s.windowsIds)
              ListTile(
                title: Text(id),
                leading: const Icon(Icons.open_in_new),
                trailing: IconButton(
                  tooltip: t('Restore this plan', 'بازیابی این سرویس'),
                  icon: const Icon(Icons.restore),
                  onPressed: s.busy ? null : () => s.recoverWindows(id),
                ),
                onTap: () => s.openCheckout(id),
              ),
            if (s.available && s.linked && s.mobile)
              TextButton(
                onPressed: s.busy ? null : s.restore,
                child: Text(t('Restore purchases', 'بازیابی خریدها')),
              ),
            if (s.available && s.linked)
              TextButton(
                onPressed: s.busy ? null : s.refresh,
                child: Text(t('Refresh plans', 'به‌روزرسانی سرویس‌ها')),
              ),
          ],
        ),
      ),
    );
  }

  String _faMessage(String message) => switch (message) {
    'Sign-in failed. Check your code and try again.' =>
      'ورود انجام نشد. کد ورود را بررسی کنید.',
    'Signed out. Saved connections remain on this device.' =>
      'از حساب خارج شدید. سرورها روی دستگاه باقی می‌مانند.',
    'Could not clear the account from secure storage.' =>
      'اطلاعات ورود از دستگاه پاک نشد. دوباره تلاش کنید.',
    'Your service is ready in Connections.' =>
      'سرویس شما در بخش «سرورها» آماده است.',
    'No verified purchase could be restored for this plan.' =>
      'خرید معتبری برای این سرویس پیدا نشد.',
    'No plans available in this storefront.' =>
      'در این فروشگاه سرویسی برای خرید وجود ندارد.',
    'Billing unavailable.' => 'پرداخت در دسترس نیست.',
    'Could not load plans. Please try again.' =>
      'فهرست سرویس‌ها دریافت نشد. دوباره تلاش کنید.',
    'Could not open checkout.' => 'صفحهٔ پرداخت باز نشد.',
    'Restore requested. Purchases will appear after verification.' =>
      'درخواست بازیابی ثبت شد. خریدها بعد از تأیید نمایش داده می‌شوند.',
    'Awaiting store confirmation.' => 'در انتظار تأیید فروشگاه',
    'Purchase cancelled or unsuccessful.' => 'خرید لغو شد یا انجام نشد.',
    'Service activation pending. Use Restore purchases before buying again.' =>
      'سرویس هنوز فعال نشده است. پیش از خرید دوباره، خرید قبلی را بازیابی کنید.',
    _ =>
      'درخواست انجام نشد. اگر پرداخت کرده‌اید، پیش از خرید دوباره از بازیابی خرید استفاده کنید.',
  };
  Future<void> _link(BuildContext context) async {
    String t(String en, String fa) => labelFor(context, en, fa);
    String value = '';
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(t('PVNetwork sign-in', 'ورود به پی‌وی‌نتورک')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(
                  'Enter your private account code. It will be stored in secure device storage. Personal profiles work without an account.',
                  'کد خصوصی حساب خود را وارد کنید. کد در حافظهٔ امن دستگاه ذخیره می‌شود. برای استفاده از کانفیگ شخصی به حساب نیاز ندارید.',
                ),
              ),
              TextField(
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                textDirection: TextDirection.ltr,
                onChanged: (v) => value = v,
                decoration: InputDecoration(
                  labelText: t('Account code', 'کد حساب'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'انصراف')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, value),
            child: Text(t('Sign in', 'ورود')),
          ),
        ],
      ),
    );
    if (mounted && code != null) await widget.store.link(code);
  }
}
