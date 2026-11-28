// Integration test for the offline journaling flow.
//
// Requires a connected device or emulator (the encrypted Drift DB uses native
// SQLCipher). Run with:
//   flutter test integration_test/app_test.dart
//
// It drives the real app: create an entry, see it in the list, open it, delete it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:yourjournal/app/bootstrap.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('create, view, and delete a journal entry', (tester) async {
    await app.bootstrap();
    await tester.pumpAndSettle();

    // Tap the "Write" FAB.
    await tester.tap(find.text('Write'));
    await tester.pumpAndSettle();

    // Enter a title and body.
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Integration day');
    await tester.enterText(
        find.widgetWithText(TextField, 'Write freely…'), 'Testing the full flow.');
    await tester.pumpAndSettle();

    // Save.
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    // It appears on the home list.
    expect(find.text('Integration day'), findsOneWidget);

    // Open it.
    await tester.tap(find.text('Integration day'));
    await tester.pumpAndSettle();
    expect(find.text('Testing the full flow.'), findsOneWidget);

    // Delete it via the confirm dialog.
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Integration day'), findsNothing);
  });
}
