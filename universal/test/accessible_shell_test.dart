import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/store/store_controller.dart';
import 'package:vpn/ui/page_frame.dart';
import 'package:vpn/ui/shell.dart';
import 'controller_lifecycle_test.dart' show MemoryRepository, StubCore;

const mainAction = ValueKey('main-action');
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('Vazirmatn');
    for (final weight in ['Regular', 'Medium', 'Bold', 'ExtraBold']) {
      font.addFont(rootBundle.load('lib/assets/fonts/Vazirmatn-$weight.ttf'));
    }
    await font.load();
  });

  Future<PVController> render(
    WidgetTester tester,
    Size size, {
    bool fa = true,
    double scale = 1,
    bool dark = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final core = StubCore('xray-core');
    final controller = PVController(MemoryRepository(), primaryAdapter: core);
    final store = StoreController(controller);
    addTearDown(controller.dispose);
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: pvTheme(dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(
            textDirection: fa ? TextDirection.rtl : TextDirection.ltr,
            child: child!,
          ),
        ),
        home: AppShell(controller: controller, store: store),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  for (final size in [
    const Size(320, 640),
    const Size(390, 844),
    const Size(768, 1024),
    const Size(1024, 720),
    const Size(1440, 900),
  ]) {
    for (final fa in [true, false]) {
      testWidgets('One-tap server setup and navigation $size RTL=$fa', (
        tester,
      ) async {
        final c = await render(tester, size, fa: fa, dark: !fa);
        String t(String en, String persian) => fa ? persian : en;
        final action = find.byKey(mainAction);
        expect(action.hitTestable(), findsOneWidget);
        expect(tester.getSize(action).height, greaterThanOrEqualTo(60));
        expect(find.text(t('Not connected', 'وصل نیستید')), findsOneWidget);
        await tester.tap(action);
        await tester.pumpAndSettle();
        final more = find.text(t('More options', 'روش‌های دیگر'));
        await tester.ensureVisible(more);
        await tester.tap(more);
        await tester.pumpAndSettle();
        final manual = find.text(t('Manual configuration', 'ورود دستی'));
        await tester.ensureVisible(manual);
        await tester.tap(manual);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField),
          'vless://synthetic@demo.invalid:443?security=tls#Valley',
        );
        await tester.tap(find.text(t('Import', 'افزودن')));
        await tester.pumpAndSettle();
        expect(c.profiles, hasLength(1));
        expect(c.linkState, PVLinkState.disconnected);
        expect(find.text(t('Connect', 'اتصال')), findsOneWidget);
        expect(action.hitTestable(), findsOneWidget);
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(c.linkState, PVLinkState.connected);
        expect(find.text(t('Disconnect', 'قطع اتصال')), findsOneWidget);
        await tester.tap(action);
        // Broadcast stream cancellation may complete outside the fake clock.
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pumpAndSettle();
        expect(c.linkState, PVLinkState.disconnected);
        await tester.tap(find.byKey(const ValueKey('change-server')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Valley'));
        await tester.pumpAndSettle();
        expect(action, findsOneWidget);
        for (final tab in [1, 2, 3, 0]) {
          final target = find.byKey(ValueKey('nav-$tab'));
          expect(tester.getSize(target).height, greaterThanOrEqualTo(48));
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
  for (final fa in [true, false]) {
    testWidgets('Large print keeps the main action accessible RTL=$fa', (
      tester,
    ) async {
      final c = await render(tester, const Size(320, 640), fa: fa, scale: 2);
      expect(find.byKey(mainAction).hitTestable(), findsOneWidget);
      await c.addRaw('ikev2://test.example');
      await tester.pumpAndSettle();
      expect(find.byKey(mainAction).hitTestable(), findsOneWidget);
      for (final tab in [1, 2, 3, 0]) {
        await tester.tap(find.byKey(ValueKey('nav-$tab')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }
  testWidgets('Accessible touch targets, labels and contrast on home', (
    tester,
  ) async {
    await render(tester, const Size(390, 844));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });
}
