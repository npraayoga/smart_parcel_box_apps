import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/layout/responsive.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/providers.dart';
import '../history/activity_screen.dart';

/// Admin: status kotak + PIN master, aktivitas kotak, dan log akses.
class BoxScreen extends StatelessWidget {
  const BoxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: ScreenScaffold(
        title: 'Kotak',
        showSettings: false,
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Status & PIN'),
            Tab(text: 'Aktivitas'),
            Tab(text: 'Log akses'),
          ],
        ),
        body: const TabBarView(
          children: [_StatusTab(), BoxActivityTab(), _LogsTab()],
        ),
      ),
    );
  }
}

class _StatusTab extends ConsumerWidget {
  const _StatusTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(boxStatusProvider);
    return AsyncBody<BoxStatus>(
      value: status,
      onRetry: () => ref.invalidate(boxStatusProvider),
      data: (s) => PageList(children: [
        _StatusCard(status: s),
        const _PinValidityCard(),
        const _MasterPinCard(),
      ]),
    );
  }
}

/// Atur berapa lama PIN penghuni berlaku. Berlaku untuk PIN yang dibuat
/// sesudahnya; PIN yang sudah terbit tidak berubah. Nilai dan batas min/maks
/// dibaca dari server (GET /api/pin-settings) saat layar dibuka.
class _PinValidityCard extends ConsumerStatefulWidget {
  const _PinValidityCard();

  @override
  ConsumerState<_PinValidityCard> createState() => _PinValidityCardState();
}

class _PinValidityCardState extends ConsumerState<_PinValidityCard> {
  static const _presets = [15, 30, 60, 180, 360, 720, 1440];

  /// Nilai yang sedang diubah pengguna (null = belum diubah, ikut nilai server).
  int? _draft;
  bool _busy = false;

  Future<void> _save() async {
    final value = _draft;
    if (value == null) return;
    setState(() => _busy = true);
    try {
      final saved = await ref
          .read(pinSettingsRepositoryProvider)
          .setValidityMinutes(value);
      // Baca ulang dari server setelah menyimpan (bukan stream).
      ref.invalidate(pinSettingsProvider);
      if (!mounted) return;
      setState(() => _draft = null);
      showMessage(context, 'Durasi PIN diatur ke ${Fmt.minutes(saved)}.');
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(pinSettingsProvider);
    return AppCard(
      child: settings.when(
        loading: () => const SizedBox(height: 120, child: LoadingView()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(pinSettingsProvider),
        ),
        data: _buildForm,
      ),
    );
  }

  Widget _buildForm(PinSettings s) {
    final theme = Theme.of(context);
    final current = (_draft ?? s.ttlMinutes).clamp(s.minMinutes, s.maxMinutes);
    final changed = _draft != null && _draft != s.ttlMinutes;
    // Langkah 5 menit bila rentang kelipatan 5; selain itu 1 menit.
    final span = s.maxMinutes - s.minMinutes;
    final step = span % 5 == 0 ? 5 : 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Durasi PIN penghuni',
                  style: theme.textTheme.titleMedium),
            ),
            Text(
              Fmt.minutes(current),
              style: theme.textTheme.titleLarge
                  ?.copyWith(color: theme.colorScheme.primary),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Berlaku untuk PIN yang dibuat setelah disimpan. PIN sekali pakai. '
          'Rentang ${Fmt.minutes(s.minMinutes)} – ${Fmt.minutes(s.maxMinutes)}.',
          style: theme.textTheme.bodySmall,
        ),
        Slider.adaptive(
          value: current.toDouble(),
          min: s.minMinutes.toDouble(),
          max: s.maxMinutes.toDouble(),
          divisions: span ~/ step,
          label: Fmt.minutes(current),
          onChanged: _busy
              ? null
              : (v) => setState(() {
                    final snapped =
                        s.minMinutes + ((v - s.minMinutes) / step).round() * step;
                    _draft = snapped.clamp(s.minMinutes, s.maxMinutes);
                  }),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in _presets)
              if (m >= s.minMinutes && m <= s.maxMinutes)
                ChoiceChip(
                  label: Text(Fmt.minutes(m)),
                  selected: current == m,
                  onSelected: _busy ? null : (_) => setState(() => _draft = m),
                ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: (_busy || !changed) ? null : _save,
          child: const Text('Simpan durasi'),
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});

  final BoxStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        status.online ? StatusColors.good(context) : StatusColors.bad(context);
    return AppCard(
      child: Row(
        children: [
          Icon(status.online ? Icons.wifi : Icons.wifi_off, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Kotak ${status.boxId}', style: theme.textTheme.titleMedium),
                if (status.lastSeen != null)
                  Text('Terakhir terlihat ${Fmt.dateTime(status.lastSeen!)}',
                      style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          StatusChip(label: status.online ? 'Online' : 'Offline', color: color),
        ],
      ),
    );
  }
}

class _MasterPinCard extends ConsumerStatefulWidget {
  const _MasterPinCard();

  @override
  ConsumerState<_MasterPinCard> createState() => _MasterPinCardState();
}

class _MasterPinCardState extends ConsumerState<_MasterPinCard> {
  final _formKey = GlobalKey<FormState>();
  final _pin = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _save({required bool random}) async {
    if (!random && !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(boxRepositoryProvider)
          .setMasterPin(pin: random ? null : _pin.text);
      _pin.clear(); // jangan biarkan PIN tertinggal di kolom input
      if (!mounted) return;
      if (result != null) {
        // PIN acak hanya ditampilkan sekali.
        await showAdaptiveDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog.adaptive(
            title: const Text('PIN master baru'),
            content: SelectableText(
              result,
              style: Theme.of(ctx).textTheme.displaySmall?.copyWith(
                    letterSpacing: 4,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Selesai'),
              ),
            ],
          ),
        );
        if (mounted) {
          showMessage(context, 'PIN master diperbarui. Catat sekarang; tidak akan ditampilkan lagi.');
        }
      } else {
        showMessage(context, 'PIN master diperbarui.');
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('PIN master', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              '8 digit. PIN tidak disimpan dan tidak dapat dilihat lagi setelah diatur.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pin,
              keyboardType: TextInputType.number,
              obscureText: true,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(8),
              ],
              decoration: const InputDecoration(labelText: 'PIN master baru'),
              validator: (v) =>
                  (v == null || v.length != 8) ? 'PIN harus 8 digit' : null,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : () => _save(random: false),
              child: const Text('Simpan PIN master'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : () => _save(random: true),
              child: const Text('Buat PIN acak'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogsTab extends ConsumerWidget {
  const _LogsTab();

  (String, IconData) _describe(AccessLog l, Map<String, AppUser> names) {
    switch (l.type) {
      case AccessLogType.openUser:
        final who = names[l.userId]?.label ?? 'Penghuni tidak dikenal';
        return ('$who membuka kotak', Icons.lock_open_outlined);
      case AccessLogType.openMaster:
        return ('Admin / PIN master membuka kotak',
            Icons.admin_panel_settings_outlined);
      case AccessLogType.failed:
        return ('Percobaan PIN gagal', Icons.gpp_bad_outlined);
      case AccessLogType.doorClosed:
        return ('Pintu kotak ditutup', Icons.door_front_door_outlined);
      case AccessLogType.packageIn:
        return ('Paket masuk terdeteksi', Icons.move_to_inbox_outlined);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(allLogsProvider);
    // Nama penghuni digabung dari koleksi users (userId → label).
    final names = {
      for (final u in ref.watch(residentsProvider).value ?? const <AppUser>[])
        u.id: u,
    };
    final theme = Theme.of(context);

    return AsyncBody<List<AccessLog>>(
      value: logs,
      onRetry: () => ref.invalidate(allLogsProvider),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyView(
              icon: Icons.history, message: 'Belum ada log akses');
        }
        return PageList(children: [
          for (final l in list)
            Builder(builder: (context) {
              final (text, icon) = _describe(l, names);
              final isFailed = l.type == AccessLogType.failed;
              return AppCard(
                onTap: () => showAppSheet(
                  context,
                  (_) => _LogDetail(text: text, log: l),
                ),
                child: Row(
                  children: [
                    Icon(icon,
                        color: isFailed
                            ? StatusColors.bad(context)
                            : theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(text, style: theme.textTheme.titleSmall),
                          Text(Fmt.dateTime(l.at),
                              style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ]);
      },
    );
  }
}

class _LogDetail extends StatelessWidget {
  const _LogDetail({required this.text, required this.log});

  final String text;
  final AccessLog log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String cm(num? v) => v == null ? '-' : '$v cm';
    return Padding(
      padding: EdgeInsets.all(pagePadding(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          _Row('Waktu', Fmt.dateTime(log.at)),
          _Row('Kotak', log.boxId),
          _Row('Jarak sebelum', cm(log.distanceBefore)),
          _Row('Jarak sesudah', cm(log.distanceAfter)),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
              width: 120,
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          Expanded(
              child: Text(value, style: Theme.of(context).textTheme.titleSmall)),
        ],
      ),
    );
  }
}
