import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout/responsive.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/providers.dart';

/// Riwayat paket penghuni (real-time), dengan foto bila ada.
class PackagesScreen extends ConsumerWidget {
  const PackagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packages = ref.watch(myPackagesProvider);
    return ScreenScaffold(
      title: 'Paket',
      body: AsyncBody<List<ParcelPackage>>(
        value: packages,
        onRetry: () => ref.invalidate(myPackagesProvider),
        data: (list) {
          if (list.isEmpty) {
            return const EmptyView(
              icon: Icons.inventory_2_outlined,
              message: 'Belum ada paket',
              hint: 'Paket yang diinput kurir untuk Anda akan muncul di sini.',
            );
          }
          return PageList(children: [
            for (final p in list) _PackageTile(package: p),
          ]);
        },
      ),
    );
  }
}

class _PackageTile extends StatelessWidget {
  const _PackageTile({required this.package});

  final ParcelPackage package;

  (String, Color) _status(BuildContext c) => switch (package.status) {
        PackageStatus.waiting => ('Menunggu masuk', StatusColors.warn(c)),
        PackageStatus.stored => ('Di dalam kotak', StatusColors.good(c)),
        PackageStatus.picked => ('Sudah diambil', StatusColors.neutral(c)),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = _status(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(package.courier, style: theme.textTheme.titleMedium),
              ),
              StatusChip(label: label, color: color),
            ],
          ),
          if (package.trackingNumber != null) ...[
            const SizedBox(height: 4),
            Text('Resi: ${package.trackingNumber}',
                style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: 8),
          _TimeLine('Dicatat', package.createdAt),
          if (package.storedAt != null) _TimeLine('Masuk kotak', package.storedAt!),
          if (package.pickedAt != null) _TimeLine('Diambil', package.pickedAt!),
          if (package.hasPhoto) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => showPackagePhoto(context, package.id),
              icon: const Icon(Icons.photo_outlined),
              label: const Text('Lihat foto'),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeLine extends StatelessWidget {
  const _TimeLine(this.label, this.time);

  final String label;
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          SizedBox(width: 96, child: Text(label, style: style)),
          Text(Fmt.dateTime(time), style: style),
        ],
      ),
    );
  }
}

/// Mengambil URL foto sementara (berlaku 15 menit) lalu menampilkannya.
/// URL tidak disimpan/di-cache; setiap dibuka diminta ulang ke server.
Future<void> showPackagePhoto(BuildContext context, String packageId) {
  return showAppSheet(context, (_) => _PhotoSheet(packageId: packageId));
}

class _PhotoSheet extends ConsumerStatefulWidget {
  const _PhotoSheet({required this.packageId});
  final String packageId;

  @override
  ConsumerState<_PhotoSheet> createState() => _PhotoSheetState();
}

class _PhotoSheetState extends ConsumerState<_PhotoSheet> {
  late Future<String> _url;

  @override
  void initState() {
    super.initState();
    _url = ref.read(packageRepositoryProvider).fetchPhotoUrl(widget.packageId);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(pagePadding(context)),
      child: FutureBuilder<String>(
        future: _url,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(height: 240, child: LoadingView());
          }
          if (snap.hasError) {
            return SizedBox(
              height: 240,
              child: ErrorView(
                error: snap.error!,
                onRetry: () => setState(() => _url = ref
                    .read(packageRepositoryProvider)
                    .fetchPhotoUrl(widget.packageId)),
              ),
            );
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: PackagePhoto(
              url: snap.data!,
              // Tautan kedaluwarsa (403) → minta tautan baru ke server.
              onRetry: () => setState(() => _url = ref
                  .read(packageRepositoryProvider)
                  .fetchPhotoUrl(widget.packageId)),
            ),
          );
        },
      ),
    );
  }
}

/// Menampilkan foto. URL berskema `mock://` menampilkan gambar placeholder
/// lokal (digambar di kode, tanpa berkas aset).
class PackagePhoto extends StatelessWidget {
  const PackagePhoto({super.key, required this.url, this.onRetry});

  final String url;

  /// Dipanggil bila foto gagal dimuat (mis. tautan sudah kedaluwarsa).
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (url.startsWith('mock://')) {
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: ColoredBox(
          color: theme.colorScheme.primary.withValues(alpha: 0.10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.inventory_2,
                  size: 72, color: theme.colorScheme.primary),
              const SizedBox(height: 8),
              Text('Foto contoh (mode demo)',
                  style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
      );
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const AspectRatio(aspectRatio: 4 / 3, child: LoadingView()),
      errorBuilder: (_, _, _) => AspectRatio(
        aspectRatio: 4 / 3,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.broken_image_outlined, size: 48),
            const SizedBox(height: 8),
            const Text('Foto gagal dimuat'),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
