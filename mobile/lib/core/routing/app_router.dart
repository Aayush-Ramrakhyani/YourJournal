import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_page.dart';
import '../../features/calendar/calendar_page.dart';
import '../../features/journal/editor_page.dart';
import '../../features/journal/home_page.dart';
import '../../features/journal/journal_entry.dart';
import '../../features/journal/view_entry_page.dart';
import '../../features/settings/settings_page.dart';
import '../../features/stats/stats_page.dart';

/// Shared fade+slide transition so navigation feels smooth and consistent.
CustomTransitionPage<void> _page(Widget child, {Object? key}) {
  return CustomTransitionPage<void>(
    key: ValueKey(key ?? child.runtimeType),
    child: child,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', pageBuilder: (_, _) => _page(const HomePage())),
    GoRoute(
      path: '/editor',
      pageBuilder: (_, state) {
        // Accepts EditorArgs (seed date / existing) or a bare JournalEntry (edit).
        final extra = state.extra;
        if (extra is EditorArgs) {
          return _page(EditorPage(existing: extra.existing, seedDate: extra.seedDate),
              key: extra.existing?.clientId ?? 'new');
        }
        if (extra is JournalEntry) {
          return _page(EditorPage(existing: extra), key: extra.clientId);
        }
        return _page(const EditorPage(), key: 'new');
      },
    ),
    GoRoute(
      path: '/entry',
      pageBuilder: (_, state) {
        final entry = state.extra as JournalEntry;
        return _page(ViewEntryPage(clientId: entry.clientId), key: entry.clientId);
      },
    ),
    GoRoute(path: '/calendar', pageBuilder: (_, _) => _page(const CalendarPage())),
    GoRoute(path: '/stats', pageBuilder: (_, _) => _page(const StatsPage())),
    GoRoute(path: '/settings', pageBuilder: (_, _) => _page(const SettingsPage())),
    GoRoute(path: '/login', pageBuilder: (_, _) => _page(const LoginPage())),
  ],
);
