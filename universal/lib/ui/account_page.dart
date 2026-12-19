import 'package:flutter/material.dart';
import 'brand_mark.dart';
import '../controller.dart';
import 'add_connection.dart';
import 'page_frame.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key, required this.controller, required this.openStore});
  final PVController controller;
  final VoidCallback openStore;
  @override
  Widget build(BuildContext context) => PageFrame(
    title: 'PVNetwork',
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const BrandMark(size: 96),
          const SizedBox(height: 16),
          Text('PVNetwork', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('Personal profiles work without an account.'),
          const SizedBox(height: 14),
          const Text('کانفیگ شخصی خود را وارد کنید یا سرویس‌های پی‌وی‌نتورک را ببینید.',textDirection:TextDirection.rtl),
          const SizedBox(height:16),
          FilledButton.icon(onPressed:openStore,icon:const Icon(Icons.storefront_outlined),label:const Text('سرویس‌های PVNetwork')),
          TextButton.icon(onPressed:()=>showAddConnection(context,controller),icon:const Icon(Icons.add),label:const Text('Import a personal profile')),
          for(final p in controller.profiles.where((p)=>p.sourceType=='pvnetwork'))
            ListTile(leading: const Icon(Icons.verified_outlined),title:Text(p.name),subtitle:Text(p.protocol)),
        ]),
      ),
    ),
  );
}
