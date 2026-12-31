import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vpn/controller.dart';
import 'package:vpn/core/engine/openvpn_adapter.dart';
import 'package:vpn/core/storage/profile_repository.dart';
import 'package:vpn/core/storage/secret_store.dart';
import 'package:vpn/ui/add_connection.dart';
import 'package:vpn/ui/credentials.dart';

Future<void> openDialog(
  WidgetTester tester,
  void Function(BuildContext) show,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  for (final manual in [true, false]) {
    testWidgets(
      'Cancel a focused ${manual ? "manual" : "subscription"} dialog twice',
      (tester) async {
        final controller = PVController(
          ProfileRepository(secretStore: InMemorySecretStore()),
        );
        addTearDown(controller.dispose);
        await openDialog(
          tester,
          (context) => (manual ? showManualDialog : showSubscriptionDialog)(
            context,
            controller,
          ),
        );
        for (var cycle = 0; cycle < 2; cycle++) {
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .controller
                .text,
            isEmpty,
          );
          await tester.enterText(
            find.byType(TextField),
            'https://vpn.test/profile',
          );
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsNothing);
          expect(tester.takeException(), isNull);
          if (cycle == 0) {
            await tester.tap(find.text('Open'));
            await tester.pumpAndSettle();
          }
        }
        expect(controller.profiles, isEmpty);
      },
    );
  }

  testWidgets('Keep VPN credentials valid through the dismissal transition', (
    tester,
  ) async {
    Credentials? result;
    await openDialog(tester, (context) async {
      result = await promptCredentials(context, true, true, ipsec: true);
    });
    final fields = find.byType(TextField);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(fields.at(0), ' user ');
    await tester.enterText(fields.at(1), 'password ');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(fields.at(2), 'key');
    await tester.pump();
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(result, (
      username: 'user',
      password: 'password ',
      keyPassword: 'key',
    ));
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
