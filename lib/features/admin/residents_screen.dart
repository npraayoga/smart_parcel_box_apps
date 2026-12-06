import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/layout/responsive.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/providers.dart';

enum _Filter { all, active, inactive }

/// Kelola penghuni: ubah nama/kamar, aktifkan atau nonaktifkan.
class ResidentsScreen extends ConsumerStatefulWidget {
  const ResidentsScreen({super.key});

  @override
  ConsumerState<ResidentsScreen> createState() => _ResidentsScreenState();
}

class _ResidentsScreenState extends ConsumerState<ResidentsScreen> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final residents = ref.watch(residentsProvider);
    return ScreenScaffold(
      title: 'Penghuni',
      showSettings: false,
      body: AsyncBody<List<AppUser>>(
        value: residents,
        onRetry: () => ref.invalidate(residentsProvider),
        data: (all) {
          // Pending ditangani di tab Persetujuan.
          final list = all.where((u) {
            return switch (_filter) {
              _Filter.all => u.status != UserStatus.pending,
              _Filter.active => u.status == UserStatus.active,
              _Filter.inactive => u.status == UserStatus.inactive,
            };
          }).toList();

          return PageList(children: [
            SegmentedButton<_Filter>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: _Filter.all, label: Text('Semua')),
                ButtonSegment(value: _Filter.active, label: Text('Aktif')),
                ButtonSegment(value: _Filter.inactive, label: Text('Nonaktif')),
              ],
              selected: {_filter},
              onSelectionChanged: (s) => setState(() => _filter = s.first),
            ),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 48),
                child: EmptyView(
                  icon: Icons.people_outline,
                  message: 'Tidak ada penghuni',
                ),
              ),
            for (final u in list) _ResidentTile(user: u),
          ]);
        },
      ),
    );
  }
}

class _ResidentTile extends ConsumerWidget {
  const _ResidentTile({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final active = user.status == UserStatus.active;
    return AppCard(
      onTap: () => showAppSheet(context, (_) => _EditSheet(user: user)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.name, style: theme.textTheme.titleMedium),
                Text('Kamar ${user.room}', style: theme.textTheme.bodyMedium),
                if (user.email != null)
                  Text(user.email!, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusChip(
            label: active ? 'Aktif' : 'Nonaktif',
            color: active ? StatusColors.good(context) : StatusColors.neutral(context),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _EditSheet extends ConsumerStatefulWidget {
  const _EditSheet({required this.user});

  final AppUser user;

  @override
  ConsumerState<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends ConsumerState<_EditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _room;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.user.name);
    _room = TextEditingController(text: widget.user.room);
  }

  @override
  void dispose() {
    _name.dispose();
    _room.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        Navigator.pop(context);
        showMessage(context, done);
      }
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final repo = ref.read(userAdminRepositoryProvider);
    await _run(
      () => repo.updateUser(widget.user.id,
          name: _name.text.trim(), room: _room.text.trim()),
      'Data penghuni disimpan.',
    );
  }

  Future<void> _toggle() async {
    final activating = widget.user.status != UserStatus.active;
    if (!activating) {
      final ok = await confirmDialog(
        context,
        title: 'Nonaktifkan penghuni?',
        message: 'PIN aktif ${widget.user.label} akan dicabut dan '
            'penghuni diberi tahu.',
        confirmLabel: 'Nonaktifkan',
        destructive: true,
      );
      if (!ok) return;
    }
    final repo = ref.read(userAdminRepositoryProvider);
    await _run(
      () => repo.updateUser(widget.user.id,
          status: activating ? UserStatus.active : UserStatus.inactive),
      activating ? 'Penghuni diaktifkan.' : 'Penghuni dinonaktifkan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = widget.user.status == UserStatus.active;
    return Padding(
      padding: EdgeInsets.all(pagePadding(context)),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Ubah penghuni', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Nama lengkap'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _room,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Nomor kamar'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Nomor kamar wajib diisi'
                  : null,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('Simpan'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : _toggle,
              style: active
                  ? OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error)
                  : null,
              child: Text(active ? 'Nonaktifkan' : 'Aktifkan'),
            ),
          ],
        ),
      ),
    );
  }
}
