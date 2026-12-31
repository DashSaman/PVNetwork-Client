import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/xray_adapter.dart';
import 'package:vpn/core/engine/region_routes.dart';
import 'package:vpn/core/import/profile_detector.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/core/store/store_controller.dart';
import 'package:vpn/core/store/telegram_sales.dart';
import 'package:vpn/ui/messages.dart';
import 'package:vpn/ui/page_frame.dart';
import 'package:vpn/ui/privacy_gate.dart';
import 'package:vpn/ui/shell.dart';
import 'multiprotocol_test.dart' show wgTestProfile;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'Fallback glyphs are available on every primary and secondary action',
    () {
      for (final name in ['PVText', 'PVHans', 'PVJapan']) {
        expect(
          File('lib/assets/locales/$name.ttf').lengthSync(),
          greaterThan(10000),
        );
      }
      for (final language in languageNames.keys) {
        final theme = pvTheme(Brightness.light, language: language);
        for (final style in [
          theme.filledButtonTheme.style,
          theme.outlinedButtonTheme.style,
          theme.textButtonTheme.style,
        ]) {
          expect(style!.textStyle!.resolve({})!.fontFamilyFallback, [
            'PVText',
            if (language == 'ja') ...[
              'PVJapan',
              'PVHans',
            ] else ...[
              'PVHans',
              'PVJapan',
            ],
          ]);
        }
      }
    },
  );

  test('All static labels and placeholders have translations', () {
    final call = RegExp(
      r"\b(?:t|labelFor)\(\s*(?:(?:context|ctx),\s*)?'([^'\n]+)'\s*,\s*'([^'\n]+)'",
    );
    final keys = <String>{};
    for (final file in Directory('lib/ui').listSync().whereType<File>()) {
      final body = file.readAsStringSync();
      keys.addAll(call.allMatches(body).map((m) => m[1]!));
      if (file.path.endsWith('store_page.dart')) {
        keys.addAll(
          RegExp(r"'([^'\n]+)' =>").allMatches(body).map((m) => m[1]!),
        );
      }
    }
    expect(keys.length, greaterThan(150));
    for (final key in keys) {
      expect(translations, contains(key));
      for (final lang in ['ar', 'ru', 'zh', 'de', 'tr', 'ja']) {
        final value = translated(lang, key, '');
        expect(value, isNotEmpty);
        expect(value.contains('{n}'), key.contains('{n}'));
      }
    }
  });

  test(
    'Imported routes cannot trigger a bypass and WireGuard stays full tunnel',
    () async {
      final adapter = XrayAdapter();
      final detector = ProfileDetector();
      final p = detector
          .detect('trojan://synthetic@demo.invalid:443')
          .toProfile()
          .copyWith(routingPolicy: 'bypassIR');
      expect(await adapter.generateConfig(p), isNot(contains('domain:ir')));
      adapter.directRegion = 'IR';
      final wg = jsonDecode(
        await adapter.generateConfig(
          detector.detect(wgTestProfile()).toProfile(),
        ),
      );
      expect(
        wg['routing']['rules'].where((r) => r['outboundTag'] == 'direct'),
        isEmpty,
      );
      adapter.directRegion = 'XX';
      expect(await adapter.generateConfig(p), isNot(contains('domain:ir')));
      await adapter.dispose();
    },
  );

  for (final region in ['IR', 'IQ', 'RU', 'CN']) {
    test(
      'Offline $region direct routes include both IP families and leave DNS first',
      () async {
        final adapter = XrayAdapter()..directRegion = region;
        final p = ProfileDetector()
            .detect('trojan://synthetic@demo.invalid:443')
            .toProfile();
        final json = await adapter.generateConfig(p);
        expect(utf8.encode(json).length, lessThan(240000));
        final cfg = jsonDecode(json);
        expect(cfg['outbounds'].first['tag'], 'proxy');
        expect(cfg['routing']['domainStrategy'], 'IPIfNonMatch');
        final rules = cfg['routing']['rules'];
        expect(rules.first['outboundTag'], 'dns-out');
        expect(rules[2]['domain'], contains('domain:${region.toLowerCase()}'));
        expect(rules.last['outboundTag'], 'direct');
        final cidrs = List<String>.from(rules.last['ip']);
        expect(cidrs.length, regionCidrs[region]!.split('\n').length);
        expect(cidrs.any((s) => s.contains(':')), isTrue);
        expect(cidrs.any((s) => s.contains('.')), isTrue);
        expect(
          cidrs.any(
            (s) => s.endsWith('/0') || s.isEmpty || s.contains('geoip:'),
          ),
          isFalse,
        );
        await adapter.dispose();
      },
    );
  }

  test(
    'Only explicit language and routing preferences survive restart',
    () async {
      final repo = ProfileRepository();
      final c = PVController(repo);
      await c.updatePreferences(language: 'ar', region: 'IQ');
      c.dispose();
      final next = PVController(repo);
      await next.load();
      expect(next.preferences.value.language, 'ar');
      expect(next.preferences.value.region, 'IQ');
      expect((next.registry['xray-core'] as XrayAdapter).directRegion, 'IQ');
      await next.updatePreferences(region: 'unknown', language: 'zz');
      expect(next.preferences.value.region, 'off');
      expect(next.preferences.value.language, 'system');
      next.dispose();
    },
  );

  testWidgets('Switch privacy language before storing a preference', (
    tester,
  ) async {
    String? saved;
    var accepted = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: appLocales,
        home: PrivacyGate(
          onLanguage: (v) async {
            saved = v;
          },
          accept: () async {
            accepted = true;
          },
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final language in ['ru', 'zh', 'fa', 'de', 'tr', 'ja', 'ar']) {
      await tester.tap(find.byKey(const ValueKey('first-language')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          CheckedPopupMenuItem<String>,
          languageNames[language]!,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(translated(language, 'Before you connect', 'پیش از اتصال')),
        findsOneWidget,
      );
      expect(saved, isNull);
      expect(accepted, isFalse);
    }
    final agree = find.text('موافقة ومتابعة');
    await tester.ensureVisible(agree);
    await tester.tap(agree);
    await tester.pumpAndSettle();
    expect(saved, 'ar');
    expect(accepted, isTrue);
  });

  for (final lang in languageNames.keys) {
    for (final spec in [
      (320.0, 640.0, 2.0),
      (390.0, 844.0, 1.0),
      (1024.0, 768.0, 1.0),
    ]) {
      testWidgets('$lang actions, routing and sales at $spec', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(spec.$1, spec.$2);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final c = PVController(ProfileRepository());
        await c.addRaw('trojan://synthetic@demo.invalid:443#VPN');
        Uri? opened;
        final store = StoreController(
          c,
          sales: TelegramSales.configured(
            system: 'android',
            direct: true,
            handle: 'pvnetwork_bot',
            launch: (uri) async {
              opened = uri;
              return true;
            },
          ),
        );
        Future<void> render() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(lang),
              theme: pvTheme(Brightness.light),
              supportedLocales: appLocales,
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(spec.$3)),
                child: child!,
              ),
              home: AppShell(controller: c, store: store),
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> tap(Finder f) async {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        await render();
        final action = find.byKey(const ValueKey('main-action'));
        expect(tester.getSize(action).height, greaterThanOrEqualTo(80));
        expect(find.text(translated(lang, 'Connect', 'اتصال')), findsOneWidget);
        expect(
          Directionality.of(tester.element(action)),
          ['ar', 'fa'].contains(lang) ? TextDirection.rtl : TextDirection.ltr,
        );
        c.linkState = PVLinkState.connected;
        await render();
        expect(
          find.text(translated(lang, 'Disconnect', 'قطع اتصال')),
          findsOneWidget,
        );
        expect(tester.getSize(action).height, greaterThanOrEqualTo(80));
        c.linkState = PVLinkState.disconnected;
        await tap(find.byKey(const ValueKey('nav-3')));
        await tap(
          find.text(translated(lang, 'Internet routing', 'مسیر اینترنت')),
        );
        await tap(
          find.text(translated(lang, 'Iran directly', 'اینترنت ایران مستقیم')),
        );
        expect(c.preferences.value.region, 'IR');
        await tap(find.byKey(const ValueKey('nav-2')));
        await tap(find.byKey(const ValueKey('telegram-sales')));
        expect(opened.toString(), 'https://t.me/pvnetwork_bot');
        await tap(find.text(translated(lang, 'Support', 'پشتیبانی')));
        expect(opened.toString(), 'https://t.me/pvnetwork1');
        await tap(find.text(translated(lang, 'Channel', 'کانال رسمی')));
        expect(opened.toString(), 'https://t.me/pvnetwork0');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        store.dispose();
        c.dispose();
      });
    }
  }
}
