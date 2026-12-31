import 'package:flutter/material.dart';
import '../controller.dart';
import '../core/store/store_controller.dart';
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
  void select(int value) {
    if (mounted && index != value) setState(() => index = value);
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    String t(String en, String fa) => labelFor(context, en, fa);
    final items = [
      (t('Home', 'خانه'), Icons.home_outlined, Icons.home_rounded),
      (t('Servers', 'سرورها'), Icons.dns_outlined, Icons.dns_rounded),
      (
        widget.store.available || widget.store.telegram != null
            ? t('Buy', 'خرید')
            : t('Plans', 'اشتراک'),
        Icons.local_activity_outlined,
        Icons.local_activity_rounded,
      ),
      (
        t('Settings', 'تنظیمات'),
        Icons.settings_outlined,
        Icons.settings_rounded,
      ),
    ];
    final view = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final wide = view.width >= 920;
    final sideWidth = scale > 1.3 ? 255.0 : 202.0;
    final body = switch (index) {
      1 => ConnectionsPage(
        controller: widget.controller,
        onPicked: () => select(0),
      ),
      2 => StorePage(store: widget.store),
      3 => SettingsPage(controller: widget.controller),
      _ => HomePage(
        controller: widget.controller,
        openConnections: () => select(1),
        openPlans: () => select(2),
      ),
    };
    final pairs = scale > 1.42 && view.width < 510;
    Widget destination(int i) {
      final selected = i == index;
      final item = items[i];
      final color = selected ? s.primary : s.onSurfaceVariant;
      final icon = Icon(
        selected ? item.$3 : item.$2,
        size: 27,
        color: selected && !wide && !pairs ? s.onPrimary : color,
      );
      final text = Text(
        item.$1,
        style: TextStyle(
          color: color,
          fontSize: wide ? 17 : 14,
          height: 1.55,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
        ),
        textAlign: TextAlign.center,
      );
      return Semantics(
        selected: selected,
        button: true,
        label: item.$1,
        child: Material(
          color: selected && (wide || pairs)
              ? s.primaryContainer
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: ValueKey('nav-$i'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => select(i),
            child: ExcludeSemantics(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: wide
                      ? 15
                      : pairs
                      ? 11
                      : 7,
                  horizontal: wide ? 14 : 2,
                ),
                child: wide || pairs
                    ? Row(
                        children: [
                          icon,
                          SizedBox(width: wide ? 12 : 5),
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: text,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 54,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected ? s.primary : null,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: icon,
                          ),
                          const SizedBox(height: 2),
                          text,
                        ],
                      ),
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) select(0);
      },
      child: Scaffold(
        body: wide
            ? Row(
                children: [
                  Container(
                    width: sideWidth,
                    color: s.surface,
                    child: SafeArea(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(13, 30, 13, 22),
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Wordmark(),
                          ),
                          const SizedBox(height: 44),
                          for (int i = 0; i < items.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: destination(i),
                            ),
                        ],
                      ),
                    ),
                  ),
                  VerticalDivider(width: 1, color: s.outlineVariant),
                  Expanded(child: body),
                ],
              )
            : body,
        bottomNavigationBar: wide
            ? null
            : Container(
                decoration: BoxDecoration(
                  color: s.surface,
                  border: Border(top: BorderSide(color: s.outlineVariant)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 3, 5, 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int start = 0; start < 4; start += pairs ? 2 : 4)
                          Row(
                            children: [
                              for (
                                int j = start;
                                j < start + (pairs ? 2 : 4);
                                j++
                              )
                                Expanded(child: destination(j)),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
