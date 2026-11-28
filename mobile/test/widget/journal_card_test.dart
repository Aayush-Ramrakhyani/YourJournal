import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yourjournal/core/theme/app_theme.dart';
import 'package:yourjournal/features/journal/presentation/widgets/journal_card.dart';

import '../helpers/fake_journal_store.dart';

void main() {
  testWidgets('JournalCard shows title, content, mood and fires onTap',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: JournalCard(
            entry: sampleEntry(title: 'Hiking', content: 'Great views', favorite: true),
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Hiking'), findsOneWidget);
    expect(find.text('Great views'), findsOneWidget);
    expect(find.text('🙂'), findsOneWidget); // happy mood glyph
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

    await tester.tap(find.byType(JournalCard));
    expect(tapped, isTrue);
  });
}
