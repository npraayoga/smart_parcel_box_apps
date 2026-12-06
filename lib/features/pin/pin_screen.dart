import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout/responsive.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/providers.dart';

/// PIN yang sedang aktif. autoDispose: begitu layar PIN ditutup, state (dan PIN)
/// dibuang dari memori. PIN TIDAK PERNAH ditulis ke penyimpanan lokal.
///
/// retry dimatikan: kegagalan tidak boleh memicu permintaan ulang otomatis
/// karena setiap permintaan menghabiskan jatah 6 kali per jam.
class PinController extends AsyncNotifier<PinResult> {
  @override
  Future<PinResult> build() => ref.read(pinRepositoryProvider).redeemPin();

  /// Minta PIN baru (PIN lama otomatis dicabut oleh server).
  Future<void> requestNew() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
        () => ref.read(pinRepositoryProvider).redeemPin());
  }
}

final pinControllerProvider =
    AsyncNotifierProvider.autoDispose<PinController, PinResult>(
  PinController.new,
  retry: (_, _) => null,
);

class PinScreen extends ConsumerWidget {
  const PinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(pinControllerProvider);
    final controller = ref.read(pinControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PIN kotak'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: DemoBadge()),
          ),
        ],
      ),
      body: SafeArea(
        child: state.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(error: e, onRetry: controller.requestNew),
          data: (result) => _PinBody(
            // Key membuat hitung mundur dimulai ulang untuk PIN baru.
            key: ValueKey(result.expiresAt),
            result: result,
            onRequestNew: controller.requestNew,
          ),
        ),
      ),
    );
  }
}

class _PinBody extends StatefulWidget {
  const _PinBody({super.key, required this.result, required this.onRequestNew});

  final PinResult result;
  final VoidCallback onRequestNew;

  @override
  State<_PinBody> createState() => _PinBodyState();
}

class _PinBodyState extends State<_PinBody> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _compute();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _remaining = _compute());
      if (_remaining <= Duration.zero) _timer?.cancel();
    });
  }

  Duration _compute() => widget.result.expiresAt.difference(DateTime.now());

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _grouped(String pin) {
    final half = pin.length ~/ 2;
    return '${pin.substring(0, half)} ${pin.substring(half)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expired = _remaining <= Duration.zero;
    // Total durasi berasal dari server, bukan angka tetap.
    final progress =
        (_remaining.inMilliseconds / widget.result.validFor.inMilliseconds)
            .clamp(0.0, 1.0);

    final pinCard = AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      child: Column(
        children: [
          Text(expired ? 'PIN kedaluwarsa' : 'PIN Anda',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          // FittedBox: angka besar tetap muat pada layar sempit/teks diperbesar.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _grouped(widget.result.pin),
              style: theme.textTheme.displayLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 6,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: expired
                    ? theme.colorScheme.onSurface.withValues(alpha: 0.3)
                    : theme.colorScheme.primary,
                decoration:
                    expired ? TextDecoration.lineThrough : TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Berlaku', style: theme.textTheme.bodyMedium),
                  Text(
                    expired ? 'Habis' : Fmt.countdown(_remaining),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Sekali pakai. Masukkan PIN ini di keypad kotak dan jangan '
          'dibagikan. PIN tidak disimpan di perangkat ini; setelah layar '
          'ditutup, Anda perlu meminta PIN baru.',
          style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 16),
        expired
            ? FilledButton(
                onPressed: widget.onRequestNew,
                child: const Text('Minta PIN baru'))
            : OutlinedButton(
                onPressed: widget.onRequestNew,
                child: const Text('Minta ulang (PIN lama dicabut)')),
      ],
    );

    final pad = pagePadding(context);
    return LayoutBuilder(
      builder: (context, c) {
        // Lanskap/layar lebar: PIN di kiri, hitung mundur dan tombol di kanan.
        if (c.maxWidth >= Breakpoints.twoColumn ||
            (c.maxWidth > c.maxHeight && c.maxWidth >= Breakpoints.compact)) {
          return ContentWidth(
            maxWidth: 960,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(pad),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: pinCard),
                  const SizedBox(width: 24),
                  Expanded(child: info),
                ],
              ),
            ),
          );
        }
        return ContentWidth(
          maxWidth: 560,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [pinCard, const SizedBox(height: 16), info],
            ),
          ),
        );
      },
    );
  }
}
