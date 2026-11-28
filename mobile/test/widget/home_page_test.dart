import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yourjournal/core/theme/app_theme.dart';
import 'package:yourjournal/features/journal/application/journal_providers.dart';
import 'package:yourjournal/features/journal/presentation/home_page.dart';

import '../helpers/fake_journal_store.dart';

Widget _wrap(List<Override> overrides) => ProviderScope(
      overrides: overrides,
      child: MaterialApp(theme: AppTheme.light(), home: const HomePage()),
    );

void main() {
  testWidgets('shows the empty state when there are no entries', (tester) async {
    await tester.pumpWidget(_wrap([
      entriesStreamProvider.overrideWith((ref) => Stream.value([])),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('Start your journal'), findsOneWidget);
    expect(find.text('Write your first entry'), findsOneWidget);
  });

  testWidgets('renders a list of entries', (tester) async {
    await tester.pumpWidget(_wrap([
      entriesStreamProvider.overrideWith((ref) => Stream.value([
            sampleEntry(clientId: 'a', title: 'Entry One'),
            sampleEntry(clientId: 'b', title: 'Entry Two'),
          ])),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('Entry One'), findsOneWidget);
    expect(find.text('Entry Two'), findsOneWidget);
  });
}
