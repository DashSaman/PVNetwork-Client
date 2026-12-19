import 'package:flutter/material.dart';
import '../controller.dart';
import '../core/store/store_controller.dart';
import 'account_page.dart';
import 'connections_page.dart';
import 'home_page.dart';
import 'settings_page.dart';
import 'store_page.dart';
import 'brand_mark.dart';
import 'page_frame.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller, required this.store});
  final PVController controller;
  final StoreController store;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pages = <Widget>[
      HomePage(controller: widget.controller, openConnections: () => setState(() => index = 1)),
      ConnectionsPage(controller: widget.controller),
      AccountPage(controller: widget.controller, openStore: () => setState(() => index = 3)),
      StorePage(store: widget.store),
      SettingsPage(controller: widget.controller),
    ];
    return Scaffold(
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: index,
                    extended: MediaQuery.sizeOf(context).width >= 1180,
                    onDestinationSelected: (value) => setState(() => index = value),
                    leading: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: BrandMark(size: 72),
                    ),
                    destinations: [
                      NavigationRailDestination(
                        icon: const Icon(Icons.home_outlined),
                        selectedIcon: const Icon(Icons.home),
                        label: Text(labelFor(context, 'Home', 'خانه')),
                      ),
                      NavigationRailDestination(
                        icon: const Icon(Icons.hub_outlined),
                        selectedIcon: const Icon(Icons.hub),
                        label: Text(labelFor(context, 'Connections', 'اتصال‌ها')),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.person_outline),
                        selectedIcon: Icon(Icons.person),
                        label: Text('PVNetwork'),
                      ),
                      NavigationRailDestination(
                        icon: const Icon(Icons.storefront_outlined),
                        selectedIcon: const Icon(Icons.storefront),
                        label: Text(labelFor(context, 'Store', 'فروشگاه')),
                      ),
                      NavigationRailDestination(
                        icon: const Icon(Icons.tune_outlined),
                        selectedIcon: const Icon(Icons.tune),
                        label: Text(labelFor(context, 'Settings', 'تنظیمات')),
                      ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: pages[index]),
                ],
              )
            : pages[index],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (value) => setState(() => index = value),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home),
                  label: labelFor(context, 'Home', 'خانه'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.hub_outlined),
                  selectedIcon: const Icon(Icons.hub),
                  label: labelFor(context, 'Connections', 'اتصال‌ها'),
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: 'PVNetwork',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.storefront_outlined),
                  selectedIcon: const Icon(Icons.storefront),
                  label: labelFor(context, 'Store', 'فروشگاه'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.tune_outlined),
                  selectedIcon: const Icon(Icons.tune),
                  label: labelFor(context, 'Settings', 'تنظیمات'),
                ),
              ],
            ),
    );
  }
}
