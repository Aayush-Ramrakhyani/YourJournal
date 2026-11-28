import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/mood_glyph.dart';
import '../application/journal_providers.dart';
import '../domain/journal_entry.dart';

/// Read-only entry view with a Hero-animated mood glyph and edit/delete/favorite
/// actions. It reads the entry live from the stream so edits reflect immediately.
class ViewEntryPage extends ConsumerWidget {
  const ViewEntryPage({super.key, required this.clientId});
  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = ref.watch(entriesStreamProvider);

    final JournalEntry? entry = async.maybeWhen(
      data: (list) =>
          list.where((e) => e.clientId == clientId).cast<JournalEntry?>().firstOrNull,
      orElse: () => null,
    );

    if (entry == null) {
      // Entry was deleted or not found — leave gracefully.
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This entry is no longer available.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: entry.isFavorite ? 'Unfavorite' : 'Favorite',
            icon: Icon(entry.isFavorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded),
            onPressed: () => ref
                .read(journalRepositoryProvider)
                .toggleFavorite(entry.clientId, !entry.isFavorite),
          ),
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => context.push('/editor', extra: entry),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final confirmed = await showConfirmDialog(
                context,
                title: 'Delete entry?',
                message:
                    'This will remove the entry. If cloud sync is on, it is removed from your other devices too.',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (confirmed) {
                await ref.read(journalRepositoryProvider).softDelete(entry.clientId);
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Hero(
                  tag: 'mood_${entry.clientId}',
                  child: MoodGlyph(mood: entry.mood, size: 52),
                ),
                const SizedBox(width: AppSpacing.md),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.mood.label, style: theme.textTheme.titleMedium),
                    Text(AppDateUtils.fullDate(entry.entryDate),
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(entry.title, style: theme.textTheme.displaySmall),
            const SizedBox(height: AppSpacing.md),
            SelectableText(
              entry.content.isEmpty ? '—' : entry.content,
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
