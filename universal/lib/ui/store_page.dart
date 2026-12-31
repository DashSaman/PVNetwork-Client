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
      title: s.available || s.telegram != null
          ? t('Buy a plan', 'خرید اشتراک')
          : t('My plan', 'اشتراک من'),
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
                      s.available || s.telegram != null
                          ? t('PVNetwork plans', 'سرویس‌های پی‌وی‌نتورک')
                          : t('Have a subscription?', 'اشتراک دارید؟'),
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.available
                          ? s.linked
                                ? t(
                                    'Choose a plan or restore a purchase.',
                                    'یک سرویس انتخاب کنید یا خرید قبلی را بازیابی کنید.',
                                  )
                                : t(
                                    'Sign in to see prices and buy a plan.',
                                    'برای دیدن قیمت‌ها و خرید اشتراک وارد شوید.',
                                  )
                          : s.telegram != null
                          ? t(
                              'Order on Telegram, then add your subscription link here.',
                              'در تلگرام سفارش بدهید و لینک اشتراکتان را اینجا وارد کنید.',
                            )
                          : t(
                              'Add your subscription link below. New plans are currently unavailable.',
                              'لینک اشتراک خود را اینجا وارد کنید. خرید اشتراک جدید فعلاً فعال نیست.',
                            ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    if (s.available && !s.linked) ...[
                      FilledButton.icon(
                        onPressed: s.busy ? null : () => _link(context),
                        icon: const Icon(Icons.shopping_bag_outlined),
                        label: Text(
                          t('Sign in to buy', 'ورود و خرید اشتراک'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (s.telegram case final sales?) ...[
                      FilledButton.icon(
                        key: const ValueKey('telegram-sales'),
                        onPressed: s.busy
                            ? null
                            : () async {
                                final opened = await sales.open();
                                if (!context.mounted || opened) return;
                                await showPane(
                                  context,
                                  t('Telegram did not open', 'تلگرام باز نشد'),
                                  [
                                    Text(
                                      t(
                                        'Copy this link and open it in a browser.',
                                        'این لینک را کپی کنید و در مرورگر باز کنید.',
                                      ),
                                    ),
                                    SelectableText(
                                      sales.destination.toString(),
                                      textDirection: TextDirection.ltr,
                                    ),
                                  ],
                                );
                              },
                        icon: const Icon(Icons.send_outlined),
                        label: Text(
                          t('Buy on Telegram', 'خرید از تلگرام'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    OutlinedButton.icon(
                      onPressed: () =>
                          showSubscriptionDialog(context, s.controller),
                      icon: const Icon(Icons.link),
                      label: Text(
                        t('Import subscription', 'افزودن لینک اشتراک'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (s.available && s.linked)
                      TextButton.icon(
                        onPressed: s.busy ? null : s.unlink,
                        icon: const Icon(Icons.logout),
                        label: Text(t('Sign out', 'خروج از حساب')),
                      ),
                    if (s.telegram case final contacts?) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        children: [
                          for (final contact in [
                            (
                              t('Support', 'پشتیبانی'),
                              contacts.support,
                              contacts.openSupport,
                            ),
                            (
                              t('Channel', 'کانال رسمی'),
                              contacts.channel,
                              contacts.openChannel,
                            ),
                          ])
                            TextButton(
                              onPressed: () async {
                                final opened = await contact.$3();
                                if (opened || !context.mounted) return;
                                await showPane(
                                  context,
                                  t('Telegram did not open', 'تلگرام باز نشد'),
                                  [
                                    SelectableText(
                                      contact.$2.toString(),
                                      textDirection: TextDirection.ltr,
                                    ),
                                  ],
                                );
                              },
                              child: Text(contact.$1),
                            ),
                        ],
                      ),
                    ],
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
