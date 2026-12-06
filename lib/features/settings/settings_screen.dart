import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/config/dev_settings.dart';
import '../../core/layout/responsive.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/widgets/common.dart';
import '../../data/providers.dart';

/// Pengaturan: profil, tema, bagian pengembang (hanya mode demo), keluar.
/// [embedded] = dipakai sebagai tab (admin), tanpa tombol kembali.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final themeMode = ref.watch(themeModeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
        automaticallyImplyLeading: !embedded,
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: DemoBadge()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: PageList(children: [
          if (user != null)
            AppCard(
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor:
                        theme.colorScheme.primary.withValues(alpha: 0.14),
                    child: Icon(
                      user.isAdmin
                          ? Icons.admin_panel_settings_outlined
                          : Icons.person_outline,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.label, style: theme.textTheme.titleMedium),
                        if (user.email != null)
                          Text(user.email!, style: theme.textTheme.bodySmall),
                        Text(user.isAdmin ? 'Admin' : 'Penghuni',
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Tema', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto),
                        label: Text('Otomatis')),
                    ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('Terang')),
                    ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('Gelap')),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (s) =>
                      ref.read(themeModeProvider.notifier).set(s.first),
                ),
              ],
            ),
          ),
          // Disembunyikan saat DATA_SOURCE = firebase.
          if (AppConfig.isDemo) const _DevSection(),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: () async {
              final ok = await confirmDialog(
                context,
                title: 'Keluar?',
                message: 'Anda perlu masuk lagi untuk memakai aplikasi.',
                confirmLabel: 'Keluar',
                destructive: true,
              );
              if (!ok) return;
              await ref.read(authRepositoryProvider).signOut();
              // Router mengarahkan ke layar masuk.
            },
            icon: const Icon(Icons.logout),
            label: const Text('Keluar'),
          ),
        ]),
      ),
    );
  }
}

class _DevSection extends ConsumerStatefulWidget {
  const _DevSection();

  @override
  ConsumerState<_DevSection> createState() => _DevSectionState();
}

class _DevSectionState extends ConsumerState<_DevSection> {
  late final TextEditingController _url;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: ref.read(devSettingsProvider).apiBase);
    // Nilai tersimpan dimuat asinkron; sinkronkan kolom saat tiba.
    ref.listenManual(devSettingsProvider, (prev, next) {
      if (prev?.apiBase != next.apiBase && _url.text != next.apiBase) {
        _url.text = next.apiBase;
      }
    });
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dev = ref.watch(devSettingsProvider);
    final theme = Theme.of(context);
    final notifier = ref.read(devSettingsProvider.notifier);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Mode demo / pengembang', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Hanya untuk data mock dan server demo.',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Text('Sumber PIN', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<PinSource>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: PinSource.mock, label: Text('Mock')),
              ButtonSegment(
                  value: PinSource.demoServer, label: Text('Server demo')),
            ],
            selected: {dev.pinSource},
            onSelectionChanged: (s) => notifier.setPinSource(s.first),
          ),
          if (dev.pinSource == PinSource.demoServer) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Alamat server',
                helperText: 'Emulator Android: http://10.0.2.2:3000',
              ),
              onSubmitted: (v) {
                notifier.setApiBase(v);
                showMessage(context, 'Alamat server disimpan.');
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Server demo hanya mengenali akun contoh (demo-001).',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
