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
    return PageFrame(
      title: 'PVNetwork',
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
                    const BrandMark(size: 86),
                    const SizedBox(height: 16),
                    Text(
                      'سرویس‌های پی‌وی‌نتورک',
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.available
                          ? 'انتخاب سرویس و بازیابی خرید'
                          : 'فروش در این نسخه فعال نیست. اگر اشتراک دارید، لینک آن را وارد کنید.',
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => showSubscriptionDialog(context, s.controller),
                      icon: const Icon(Icons.link),
                      label: const Text('ورود لینک اشتراک'),
                    ),
                  ],
                ),
              ),
            ),
            if (s.busy) const LinearProgressIndicator(),
            if (s.message != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(s.message!, textAlign: TextAlign.center),
              ),
            for (final plan in s.products)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(plan.title, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(plan.description),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: s.busy ? null : () => s.purchase(plan),
                        child: Text('Buy • ${plan.price}'),
                      ),
                    ],
                  ),
                ),
              ),
            for (final id in s.windowsIds)
              ListTile(
                title: Text(id),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => s.openCheckout(id),
              ),
            if (s.available && s.mobile)
              TextButton(onPressed: s.busy ? null : s.restore, child: const Text('Restore purchases')),
            if (s.available)
              TextButton(onPressed: s.busy ? null : s.refresh, child: const Text('Refresh plans')),
          ],
        ),
      ),
    );
  }
}
