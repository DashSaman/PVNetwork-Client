import 'package:flutter/material.dart';
import 'messages.dart';

String labelFor(BuildContext context, String english, String persian) =>
    translated(appLanguage(context), english, persian);

ThemeData pvTheme(Brightness brightness, {String language = 'system'}) {
  final code = language == 'system'
      ? WidgetsBinding.instance.platformDispatcher.locale.languageCode
      : language;
  final fallback = code == 'ja'
      ? const ['PVText', 'PVJapan', 'PVHans']
      : const ['PVText', 'PVHans', 'PVJapan'];
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xffe8ad34),
        brightness: brightness,
      ).copyWith(
        primary: Color(dark ? 0xfff6c85f : 0xff714600),
        onPrimary: Color(dark ? 0xff231900 : 0xffffffff),
        surface: Color(dark ? 0xff222124 : 0xffffffff),
        onSurface: Color(dark ? 0xfffff7e7 : 0xff201e1c),
        onSurfaceVariant: Color(dark ? 0xffdbd4c6 : 0xff5a5144),
        surfaceContainerLow: Color(dark ? 0xff302e2b : 0xfff8f5ee),
        primaryContainer: Color(dark ? 0xff564323 : 0xffffeac0),
        onPrimaryContainer: Color(dark ? 0xffffeccc : 0xff654100),
        outlineVariant: Color(dark ? 0xff4e4940 : 0xffe4dccf),
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Vazirmatn',
    fontFamilyFallback: fallback,
  );
  final edge = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  return base.copyWith(
    scaffoldBackgroundColor: Color(dark ? 0xff121215 : 0xfffaf7f1),
    textTheme: base.textTheme
        .copyWith(
          bodyMedium: base.textTheme.bodyMedium!.copyWith(
            fontSize: 16,
            height: 1.55,
          ),
          bodyLarge: base.textTheme.bodyLarge!.copyWith(
            fontSize: 17,
            height: 1.5,
          ),
          titleMedium: base.textTheme.titleMedium!.copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          titleLarge: base.textTheme.titleLarge!.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
          headlineSmall: base.textTheme.headlineSmall!.copyWith(
            fontSize: 25,
            fontWeight: FontWeight.w800,
          ),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
    cardTheme: CardThemeData(
      color: scheme.surface,
      margin: EdgeInsets.zero,
      shape: edge,
      elevation: 0,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    dialogTheme: DialogThemeData(backgroundColor: scheme.surface, shape: edge),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 580),
      dragHandleColor: scheme.outlineVariant,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(56, 58),
        backgroundColor: const Color(0xfff0b840),
        foregroundColor: const Color(0xff211b10),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        textStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontFamilyFallback: fallback,
          fontSize: 18,
          height: 1.4,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(52, 54),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        textStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontFamilyFallback: fallback,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide(color: scheme.outlineVariant),
        shape: edge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 50),
        textStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontFamilyFallback: fallback,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    listTileTheme: ListTileThemeData(
      minTileHeight: 66,
      iconColor: scheme.primary,
      titleTextStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        fontFamilyFallback: fallback,
        color: scheme.onSurface,
        fontSize: 17,
        height: 1.5,
        fontWeight: FontWeight.w700,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        fontFamilyFallback: fallback,
        fontSize: 15,
        height: 1.6,
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}

class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
  });
  final String title;
  final Widget child;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ),
                  ...actions,
                ],
              ),
              const SizedBox(height: 20),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

class ItemSymbol extends StatelessWidget {
  const ItemSymbol(this.icon, {super.key, this.active = false});
  final IconData icon;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? s.primary : s.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(
        icon,
        size: 25,
        color: active ? s.onPrimary : s.onPrimaryContainer,
      ),
    );
  }
}

Future<void> showPane(
  BuildContext context,
  String title,
  List<Widget> children,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (ctx) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
          ),
          const SizedBox(height: 14),
          ...children,
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(labelFor(ctx, 'Close', 'بستن')),
          ),
        ],
      ),
    ),
  ),
);
