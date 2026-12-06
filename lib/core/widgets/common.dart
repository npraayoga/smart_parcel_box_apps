import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../config/app_config.dart';
import '../errors/app_exception.dart';

/// Format tanggal/waktu bahasa Indonesia.
class Fmt {
  const Fmt._();

  static String dateTime(DateTime t) =>
      DateFormat('d MMM yyyy, HH.mm', 'id_ID').format(t.toLocal());

  /// Durasi dalam menit → "45 menit", "2 jam 30 menit", "24 jam (1 hari)".
  static String minutes(int minutes) {
    if (minutes >= 1440 && minutes % 1440 == 0) {
      final d = minutes ~/ 1440;
      return d == 1 ? '24 jam (1 hari)' : '$d hari';
    }
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m menit';
    if (m == 0) return '$h jam';
    return '$h jam $m menit';
  }

  static String countdown(Duration d) {
    final s = d.isNegative ? 0 : d.inSeconds;
    final h = s ~/ 3600;
    final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    // PIN bisa berlaku sampai 24 jam, jadi tampilkan jam bila perlu.
    return h > 0 ? '$h:$m:$sec' : '$m:$sec';
  }
}

/// Penanda "Mode demo" yang jelas selama memakai data mock.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.isDemo) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.5)),
      ),
      child: Text(
        'Mode demo',
        style: TextStyle(
          color: scheme.primary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Kerangka layar standar: app bar (penanda demo + pengaturan) dan isi terpusat.
class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({
    super.key,
    required this.title,
    required this.body,
    this.showSettings = true,
    this.bottom,
    this.actions = const [],
  });

  final String title;
  final Widget body;
  final bool showSettings;
  final PreferredSizeWidget? bottom;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        bottom: bottom,
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Center(child: DemoBadge()),
          ),
          ...actions,
          if (showSettings)
            IconButton(
              tooltip: 'Pengaturan',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => context.push('/settings'),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(top: false, child: body),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator.adaptive());
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.message,
    this.hint,
  });

  final IconData icon;
  final String message;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium),
            if (hint != null) ...[
              const SizedBox(height: 4),
              Text(hint!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.65))),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline,
                  size: 48, color: Theme.of(context).colorScheme.error),
              const SizedBox(height: 12),
              Text(friendlyError(error),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                    onPressed: onRetry, child: const Text('Coba lagi')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Menyajikan AsyncValue dengan tampilan muat/galat standar.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    // Pakai nilai terakhir bila ada, agar tidak berkedip saat data diperbarui.
    if (value.hasValue) return data(value.requireValue);
    if (value.hasError) {
      return ErrorView(error: value.error!, onRetry: onRetry);
    }
    return const LoadingView();
  }
}

/// Chip status kecil.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// Warna semantik yang tetap terbaca di tema terang dan gelap.
class StatusColors {
  const StatusColors._();

  static Color good(BuildContext c) => Theme.of(c).colorScheme.primary;
  static Color warn(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark
          ? const Color(0xFFFBBF24)
          : const Color(0xFFB45309);
  static Color bad(BuildContext c) => Theme.of(c).colorScheme.error;
  static Color neutral(BuildContext c) =>
      Theme.of(c).colorScheme.onSurface.withValues(alpha: 0.6);
}

/// Dialog konfirmasi yang menyesuaikan platform (AlertDialog.adaptive).
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Ya',
  bool destructive = false,
}) async {
  final result = await showAdaptiveDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog.adaptive(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: destructive
              ? TextButton.styleFrom(
                  foregroundColor: Theme.of(ctx).colorScheme.error)
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Bottom sheet yang mengikuti keyboard dan dibatasi lebarnya di layar besar.
Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SingleChildScrollView(child: builder(ctx)),
    ),
  );
}

/// Kartu dengan jarak isi standar.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding ?? const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }
}
