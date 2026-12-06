import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/responsive.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/providers.dart';

/// Beranda penghuni: paket di dalam kotak + tombol besar "Minta PIN".
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final packages = ref.watch(myPackagesProvider);

    return ScreenScaffold(
      title: 'Beranda',
      body: AsyncBody<List<ParcelPackage>>(
        value: packages,
        onRetry: () => ref.invalidate(myPackagesProvider),
        data: (list) {
          final stored =
              list.where((p) => p.status == PackageStatus.stored).toList();
          final waiting =
              list.where((p) => p.status == PackageStatus.waiting).toList();

          final greeting = _Greeting(label: user?.label ?? '');
          final pinCard = _PinCard(hasStored: stored.isNotEmpty);
          final inBox = _PackageGroup(
            title: 'Di dalam kotak',
            emptyText: 'Belum ada paket di dalam kotak.',
            packages: stored,
          );
          final incoming = _PackageGroup(
            title: 'Dalam perjalanan ke kotak',
            emptyText: 'Tidak ada paket yang menunggu.',
            packages: waiting,
          );

          return LayoutBuilder(
            builder: (context, c) {
              final pad = pagePadding(context);
              // Layar lebar/lanskap: PIN di kiri, paket di kanan.
              if (c.maxWidth >= Breakpoints.twoColumn) {
                return ContentWidth(
                  maxWidth: 1040,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, 8, pad, 24),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [greeting, const SizedBox(height: 16), pinCard],
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              inBox,
                              const SizedBox(height: 16),
                              incoming,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return PageList(children: [greeting, pinCard, inBox, incoming]);
            },
          );
        },
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Halo,', style: theme.textTheme.bodyLarge),
        Text(label, style: theme.textTheme.headlineSmall),
      ],
    );
  }
}

class _PinCard extends ConsumerWidget {
  const _PinCard({required this.hasStored});
  final bool hasStored;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // Durasi dari server (GET /api/pin-settings); bila belum tersedia atau
    // gagal dibaca, pakai kalimat umum agar tombol tetap bisa dipakai.
    final ttl = ref.watch(pinSettingsProvider).value?.ttlMinutes;
    final validity =
        ttl == null ? 'berlaku sementara' : 'berlaku ${Fmt.minutes(ttl)}';
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            hasStored ? 'Paket Anda sudah di kotak' : 'Buka kotak paket',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'PIN 6 digit $validity dan hanya bisa dipakai sekali.',
            style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(64)),
            onPressed: () => context.push('/pin'),
            icon: const Icon(Icons.key),
            label: const Text('Minta PIN'),
          ),
        ],
      ),
    );
  }
}

class _PackageGroup extends StatelessWidget {
  const _PackageGroup({
    required this.title,
    required this.emptyText,
    required this.packages,
  });

  final String title;
  final String emptyText;
  final List<ParcelPackage> packages;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$title (${packages.length})', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (packages.isEmpty)
          AppCard(
            child: Text(emptyText,
                style: theme.textTheme.bodyMedium?.copyWith(
                    color:
                        theme.colorScheme.onSurface.withValues(alpha: 0.65))),
          )
        else
          for (final p in packages) ...[
            AppCard(
              child: Row(
                children: [
                  Icon(Icons.inventory_2_outlined,
                      color: theme.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.courier, style: theme.textTheme.titleSmall),
                        if (p.trackingNumber != null)
                          Text(p.trackingNumber!,
                              style: theme.textTheme.bodySmall),
                        Text(
                          Fmt.dateTime(p.storedAt ?? p.createdAt),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}
