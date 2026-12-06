import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout/responsive.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/providers.dart';

/// Tab "Aktivitas" penghuni: aktivitas kotak (semua penghuni, hanya label)
/// dan riwayat pembukaan milik sendiri.
class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: ScreenScaffold(
        title: 'Aktivitas',
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Aktivitas kotak'),
            Tab(text: 'Riwayat saya'),
          ],
        ),
        body: const TabBarView(children: [BoxActivityTab(), _MyLogsTab()]),
      ),
    );
  }
}

/// Daftar "<label> membuka kotak" (boxActivity); dipakai penghuni dan admin.
class BoxActivityTab extends ConsumerWidget {
  const BoxActivityTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(boxActivityProvider);
    final theme = Theme.of(context);
    return AsyncBody<List<BoxActivity>>(
      value: activity,
      onRetry: () => ref.invalidate(boxActivityProvider),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyView(
            icon: Icons.history,
            message: 'Belum ada aktivitas',
            hint: 'Siapa yang membuka kotak akan tercatat di sini.',
          );
        }
        return PageList(children: [
          for (final a in list)
            AppCard(
              child: Row(
                children: [
                  Icon(
                    a.type == BoxActivityType.openedAdmin
                        ? Icons.admin_panel_settings_outlined
                        : Icons.lock_open_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${a.actorLabel} membuka kotak',
                            style: theme.textTheme.titleSmall),
                        Text(Fmt.dateTime(a.at),
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ]);
      },
    );
  }
}

class _MyLogsTab extends ConsumerWidget {
  const _MyLogsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(myLogsProvider);
    final theme = Theme.of(context);
    return AsyncBody<List<AccessLog>>(
      value: logs,
      onRetry: () => ref.invalidate(myLogsProvider),
      data: (all) {
        // Penghuni tidak melihat percobaan gagal; hanya pembukaan miliknya.
        final list = all.where((l) => l.type != AccessLogType.failed).toList();
        if (list.isEmpty) {
          return const EmptyView(
            icon: Icons.lock_open_outlined,
            message: 'Belum ada riwayat pembukaan',
            hint: 'Setiap kali Anda membuka kotak, waktunya tercatat di sini.',
          );
        }
        return PageList(children: [
          for (final l in list)
            AppCard(
              child: Row(
                children: [
                  Icon(Icons.lock_open_outlined,
                      color: theme.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Anda membuka kotak',
                            style: theme.textTheme.titleSmall),
                        Text(Fmt.dateTime(l.at),
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ]);
      },
    );
  }
}
