import 'package:flutter/material.dart';
import '../controller.dart';
import 'add_connection.dart';
import 'page_frame.dart';

class ConnectionsPage extends StatelessWidget {
  const ConnectionsPage({super.key, required this.controller});
  final PVController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => PageFrame(
      title: labelFor(context, 'Connections', 'اتصال‌ها'),
      actions: [
        IconButton(
          onPressed: () => showAddConnection(context, controller),
          icon: const Icon(Icons.add_circle_outline),
          tooltip: labelFor(context, 'Add connection', 'افزودن اتصال'),
        ),
      ],
      child: controller.profiles.isEmpty
          ? Card(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    const Icon(Icons.hub_outlined, size: 58),
                    const SizedBox(height: 14),
                    Text(
                      labelFor(context, 'No connections yet', 'هنوز اتصالی اضافه نکرده‌اید'),
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      labelFor(
                        context,
                        'Import a file, subscription or clipboard text to add a connection.',
                        'از فایل، لینک اشتراک یا حافظهٔ موقت برای افزودن اتصال استفاده کنید.',
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () => showAddConnection(context, controller),
                      icon: const Icon(Icons.add),
                      label: Text(labelFor(context, 'Add connection', 'افزودن اتصال')),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: controller.profiles.map((profile) {
                final active = profile.id == controller.selectedId;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                      leading: CircleAvatar(
                        backgroundColor: active
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.router_outlined,
                          color: active ? Theme.of(context).colorScheme.onPrimary : null,
                        ),
                      ),
                      title: Text(
                        profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        [
                          profile.protocol,
                          if (controller.hasEngine(profile) == false)
                            labelFor(context, 'Import only on this device', 'فقط قابل ذخیره'),
                          if (controller.hasEngine(profile) == true)
                            labelFor(context, 'Engine available', 'موتور در دسترس'),
                        ].join('  •  '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (active) const Icon(Icons.check_circle_outline, semanticLabel: 'Selected'),
                          PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'use') controller.switchProfile(profile.id);
                              if (value == 'delete') controller.remove(profile.id);
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'use', child: Text(labelFor(context, 'Use', 'انتخاب'))),
                              PopupMenuItem(value: 'delete', child: Text(labelFor(context, 'Delete', 'حذف'))),
                            ],
                          ),
                        ],
                      ),
                      onTap: () => controller.switchProfile(profile.id),
                    ),
                  ),
                );
              }).toList(),
            ),
    ),
  );
}
