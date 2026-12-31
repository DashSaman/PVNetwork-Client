import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'ui/messages.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'ui/page_frame.dart';
import 'dart:io';
import 'core/engine/openvpn_adapter.dart';
import 'core/engine/ikev2_adapter.dart';
import 'core/engine/ppp_adapter.dart';
import 'core/engine/windows_openvpn_adapter.dart';
import 'core/engine/windows_ras_adapter.dart';
import 'core/engine/windows_xray_binding.dart';
import 'core/engine/xray_adapter.dart';
import 'core/store/store_controller.dart';
import 'ui/credentials.dart';
import 'ui/privacy_gate.dart';
import 'controller.dart';
import 'core/storage/profile_repository.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Vazirmatn',
    ], await rootBundle.loadString('lib/assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks([
      'PVText, PVHans, PVJapan',
    ], await rootBundle.loadString('lib/assets/locales/LICENSES.txt'));
  });
  final repository = ProfileRepository();
  final c = PVController(
    repository,
    primaryAdapter: Platform.isWindows
        ? XrayAdapter(repository: repository, binding: WindowsXrayBinding())
        : null,
  );
  final nav = GlobalKey<NavigatorState>();
  if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
    c.registry.register(
      PppAdapter(
        c.repository,
        (ipsec) => promptCredentials(
          nav.currentState!.overlay!.context,
          true,
          ipsec,
          ipsec: ipsec,
          sstp: !ipsec,
        ),
      ),
    );
    c.registry.register(
      Ikev2Adapter(
        c.repository,
        (user, key) => promptCredentials(
          nav.currentState!.overlay!.context,
          user,
          key,
          ikev2: true,
        ),
      ),
    );
    c.registry.register(
      OpenVpnAdapter(
        c.repository,
        (user, key) =>
            promptCredentials(nav.currentState!.overlay!.context, user, key),
        loginPrompt: () => promptOpenVpnLogin(nav.currentState!.overlay!.context),
      ),
    );
  }
  if (Platform.isWindows) {
    c.registry.register(
      WindowsOpenVpnAdapter(
        c.repository,
        (user, key) =>
            promptCredentials(nav.currentState!.overlay!.context, user, key),
        loginPrompt: () => promptOpenVpnLogin(nav.currentState!.overlay!.context),
      ),
    );
    c.registry.register(
      WindowsRasAdapter(
        c.repository,
        () async => (await promptCredentials(
          nav.currentState!.overlay!.context,
          false,
          true,
          ipsec: true,
        ))?.keyPassword,
      ),
    );
  }
  final store = StoreController(c);
  runApp(
    ValueListenableBuilder(
      valueListenable: c.preferences,
      builder: (context, prefs, _) => MaterialApp(
        navigatorKey: nav,
        title: 'PVNetwork',
        themeMode: ThemeMode.values.byName(prefs.theme),
        theme: pvTheme(Brightness.light, language: prefs.language),
        supportedLocales: appLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        locale: prefs.language == 'system' ? null : Locale(prefs.language),
        darkTheme: pvTheme(Brightness.dark, language: prefs.language),
        debugShowCheckedModeBanner: false,
        home: PrivacyGate(
          onLanguage: (language) => c.updatePreferences(language: language),
          accept: () async {
            await c.load();
            c.checkEngines();
            store.initialize();
          },
          child: AppShell(controller: c, store: store),
        ),
      ),
    ),
  );
}
