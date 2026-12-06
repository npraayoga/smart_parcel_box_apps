import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/layout/responsive.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/providers.dart';

/// Daftar penghuni berstatus pending, diurutkan dari yang terlama mendaftar.
class ApprovalsScreen extends ConsumerWidget {
  const ApprovalsScreen({super.key});

  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    AppUser user,
    UserStatus status,
  ) async {
    if (status == UserStatus.inactive) {
      final ok = await confirmDialog(
        context,
        title: 'Tolak pendaftaran?',
        message: '${user.label} tidak akan bisa meminta PIN.',
        confirmLabel: 'Tolak',
        destructive: true,
      );
      if (!ok) return;
    }
    try {
      await ref.read(userAdminRepositoryProvider).updateUser(user.id, status: status);
      if (context.mounted) {
        showMessage(
          context,
          status == UserStatus.active
              ? '${user.label} disetujui.'
              : 'Pendaftaran ${user.label} ditolak.',
        );
      }
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final residents = ref.watch(residentsProvider);
    final theme = Theme.of(context);
    return ScreenScaffold(
      title: 'Persetujuan',
      showSettings: false,
      body: AsyncBody<List<AppUser>>(
        value: residents,
        onRetry: () => ref.invalidate(residentsProvider),
        data: (all) {
          final pending = all.where((u) => u.status == UserStatus.pending).toList()
            ..sort((a, b) => (a.createdAt ?? DateTime(0))
                .compareTo(b.createdAt ?? DateTime(0)));
          if (pending.isEmpty) {
            return const EmptyView(
              icon: Icons.how_to_reg_outlined,
              message: 'Tidak ada pendaftar menunggu',
              hint: 'Pendaftaran baru akan muncul di sini.',
            );
          }
          return PageList(children: [
            for (final u in pending)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(u.name, style: theme.textTheme.titleMedium),
                    Text('Kamar ${u.room}', style: theme.textTheme.bodyMedium),
                    if (u.email != null)
                      Text(u.email!, style: theme.textTheme.bodySmall),
                    if (u.createdAt != null)
                      Text('Mendaftar ${Fmt.dateTime(u.createdAt!)}',
                          style: theme.textTheme.bodySmall),
                    const SizedBox(height: 12),
                    // Tombol berdampingan; bertumpuk bila ruang sempit.
                    LayoutBuilder(builder: (context, c) {
                      final approve = FilledButton(
                        onPressed: () =>
                            _set(context, ref, u, UserStatus.active),
                        child: const Text('Setujui'),
                      );
                      final reject = OutlinedButton(
                        onPressed: () =>
                            _set(context, ref, u, UserStatus.inactive),
                        child: const Text('Tolak'),
                      );
                      if (c.maxWidth < 280) {
                        return Column(children: [
                          approve,
                          const SizedBox(height: 8),
                          reject,
                        ]);
                      }
                      return Row(children: [
                        Expanded(child: approve),
                        const SizedBox(width: 12),
                        Expanded(child: reject),
                      ]);
                    }),
                  ],
                ),
              ),
          ]);
        },
      ),
    );
  }
}
