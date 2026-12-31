import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/model/pv_profile.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/core/storage/secret_store.dart';
import 'package:vpn/core/store/catalog.dart';
import 'package:vpn/core/store/store_controller.dart';
import 'package:vpn/ui/store_page.dart';

final code = 'pv1_${'x' * 43}';

class TestShop extends StoreGateway {
  TestShop([String url = 'https://shop.example']) : super(Uri.parse(url));
  bool disabled = false;
  int restores = 0;
  @override
  Future<void> checkAccount(String value) async {
    if (value != code || disabled) throw StateError('Denied');
  }

  @override
  Future<Catalog> catalog() async => Catalog({
    Platform.localeName.split(RegExp('[-_]')).last.toUpperCase(): {
      'windows': {'plan'},
    },
  });
  @override
  Future<String> restoreWindows(String product, String value) async {
    await checkAccount(value);
    if (product != 'plan') throw StateError('No plan');
    restores++;
    return 'synthetic';
  }
}

class ShopClient extends PVController {
  ShopClient(super.repository);
  String? received;
  @override
  Future<void> deliverProfile(String value) async {
    received = value;
  }
}

void main() {
  late InMemorySecretStore secrets;
  late ShopClient client;
  late TestShop api;
  late StoreController shop;
  setUp(() {
    secrets = InMemorySecretStore();
    client = ShopClient(ProfileRepository(secretStore: secrets));
    api = TestShop();
    shop = StoreController(client, endpoint: api, platform: 'windows');
  });
  tearDown(() {
    shop.dispose();
    client.dispose();
  });
  test(
    'Account scopes are isolated and Windows restoration is verified before delivery',
    () async {
      await shop.link('bad');
      expect(secrets.values, isEmpty);
      await shop.link(code);
      expect(secrets.values.values.single, code);
      expect(shop.windowsIds, ['plan']);
      final other = StoreController(
        client,
        endpoint: TestShop('https://new.example'),
        platform: 'windows',
      );
      await other.refresh();
      expect(other.linked, isFalse);
      other.dispose();
      await shop.recoverWindows('../invalid');
      expect(client.received, isNull);
      await shop.recoverWindows('plan');
      expect(client.received, 'synthetic');
      expect(api.restores, 1);
      api.disabled = true;
      await shop.refresh();
      expect(shop.windowsIds, isEmpty);
      await shop.unlink();
      expect(secrets.values, isEmpty);
      expect(shop.linked, isFalse);
    },
  );
  test('Credentials and order data fail closed on invalid input', () async {
    expect(StoreGateway.validAccessCode(code), isTrue);
    expect(StoreGateway.validAccessCode('$code\r\n'), isFalse);
    final plain = StoreGateway(Uri.parse('http://127.0.0.1'));
    await expectLater(plain.checkAccount(code), throwsStateError);
    await expectLater(
      plain.redeem('play', 'plan', 'receipt', null),
      throwsStateError,
    );
    final reply = {
      'productId': 'plan',
      'profile': 'example',
      'verified': true,
      'active': true,
    };
    for (final expiry in [null, 1, '2099']) {
      expect(
        () => StoreGateway.verifiedProfile(
          {...reply, 'expiresAt': expiry},
          'plan',
          requireExpiry: true,
        ),
        throwsStateError,
      );
    }
    for (final sku in ['.', '..']) {
      expect(
        () => Catalog.parse({
          'version': 1,
          'markets': {
            'GB': {
              'windows': [sku],
            },
          },
        }),
        throwsFormatException,
      );
    }
  });
  test('Damaged storage cannot become an empty profile list', () {
    for (final value in ['{}', 'null', '[false]', '[{"id":"ok"},2]']) {
      expect(() => PVProfile.decodeList(value), throwsFormatException);
    }
    expect(PVProfile.decodeList('[]'), isEmpty);
  });
  testWidgets(
    'Store displays account sign-in, purchase recovery and secure sign-out',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: StorePage(store: shop)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in to PVNetwork'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        isTrue,
      );
      await tester.enterText(find.byType(TextField), code);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('plan'), findsOneWidget);
      expect(find.text(code), findsNothing);
      await tester.ensureVisible(find.byTooltip('Restore this plan'));
      await tester.tap(find.byTooltip('Restore this plan'));
      await tester.pumpAndSettle();
      expect(client.received, 'synthetic');
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(secrets.values, isEmpty);
      expect(find.text('plan'), findsNothing);
    },
  );
}
