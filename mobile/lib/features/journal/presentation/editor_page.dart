import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/widgets/mood_glyph.dart';
import '../application/editor_controller.dart';
import '../domain/journal_entry.dart';
import 'widgets/mood_picker_sheet.dart';

/// Arguments for the editor route: either an [existing] entry to edit, or a
/// [seedDate] to pre-date a brand-new entry (used by the calendar's "Add" shortcut).
class EditorArgs {
  const EditorArgs({this.existing, this.seedDate});
  final JournalEntry? existing;
  final DateTime? seedDate;
}

/// Create / edit screen with debounced autosave and an inline save-status indicator.
/// The writing surface is kept deliberately uncluttered (title + body + mood + date).
class EditorPage extends ConsumerStatefulWidget {
  const EditorPage({super.key, this.existing, this.seedDate});
  final JournalEntry? existing;
  final DateTime? seedDate;

  @override
  ConsumerState<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends ConsumerState<EditorPage> {
  late final TextEditingController _title;
  late final TextEditingController _content;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.existing?.title ?? '');
    _content = TextEditingController(text: widget.existing?.content ?? '');
    // Pre-date a new entry to the day the user picked in the calendar.
    if (widget.existing == null && widget.seedDate != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(editorControllerProvider(null).notifier).setDate(widget.seedDate!);
      });
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _onExit() async {
    // Flush any pending edits so nothing is lost on back-navigation.
    final controller = ref.read(editorControllerProvider(widget.existing).notifier);
    final state = ref.read(editorControllerProvider(widget.existing));
    if (state.canSave && state.hasChanges) {
      await controller.save(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final arg = widget.existing;
    final controller = ref.read(editorControllerProvider(arg).notifier);
    final state = ref.watch(editorControllerProvider(arg));

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) => _onExit(),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () async {
              await _onExit();
              if (context.mounted) Navigator.pop(context);
            },
          ),
          title: Text(state.isNew ? 'New entry' : 'Edit entry'),
          actions: [
            _SaveStatus(status: state.saveStatus),
            const SizedBox(width: AppSpacing.sm),
            FilledButton(
              onPressed: state.canSave
                  ? () async {
                      final ok = await controller.save();
                      if (ok && context.mounted) Navigator.pop(context);
                    }
                  : null,
              child: const Text('Save'),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => _pickDate(context, controller, state.entry.entryDate),
                      child: Row(
                        children: [
                          const Icon(Icons.event_rounded, size: 18),
                          const SizedBox(width: AppSpacing.xs),
                          Text(AppDateUtils.fullDate(state.entry.entryDate),
                              style: theme.textTheme.labelLarge),
                        ],
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () async {
                        final mood = await showMoodPicker(context, state.entry.mood);
                        if (mood != null) controller.setMood(mood);
                      },
                      child: MoodGlyph(mood: state.entry.mood, size: 40),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  style: theme.textTheme.headlineMedium,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    counterText: '',
                    hintText: 'Title',
                  ),
                  onChanged: controller.setTitle,
                ),
                const Divider(),
                Expanded(
                  child: TextField(
                    controller: _content,
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    maxLines: null,
                    expands: true,
                    style: theme.textTheme.bodyLarge,
                    decoration: const InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      hintText: 'Write freely…',
                    ),
                    onChanged: controller.setContent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate(
      BuildContext context, EditorController controller, DateTime current) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2016),
      lastDate: DateTime(2100),
    );
    if (picked != null) controller.setDate(picked);
  }
}

/// Small animated indicator reflecting autosave/save state.
class _SaveStatus extends StatelessWidget {
  const _SaveStatus({required this.status});
  final SaveStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color, label) = switch (status) {
      SaveStatus.saving => (Icons.sync_rounded, theme.colorScheme.primary, 'Saving'),
      SaveStatus.saved => (Icons.check_circle_rounded, theme.colorScheme.primary, 'Saved'),
      SaveStatus.error => (Icons.error_outline_rounded, theme.colorScheme.error, 'Error'),
      SaveStatus.idle => (null, null, null),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: icon == null
          ? const SizedBox.shrink()
          : Row(
              key: ValueKey(status),
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 4),
                Text(label!, style: theme.textTheme.labelSmall?.copyWith(color: color)),
              ],
            ),
    );
  }
}
