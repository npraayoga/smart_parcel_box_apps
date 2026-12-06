import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/widgets/common.dart';
import '../../data/models/models.dart';
import '../../data/providers.dart';
import 'auth_widgets.dart';

/// Menunggu pengguna memverifikasi email.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && done != null) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authRepositoryProvider);
    final email = ref.watch(sessionProvider).value?.email ?? '';
    return AuthScaffold(
      title: 'Verifikasi email',
      subtitle: 'Kami mengirim tautan verifikasi ke $email. '
          'Buka email Anda, klik tautannya, lalu kembali ke sini.',
      children: [
        BusyButton(
          label: 'Saya sudah verifikasi',
          busy: _busy,
          onPressed: () => _run(auth.reload),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () => _run(auth.sendEmailVerification,
                  done: 'Email verifikasi dikirim ulang.'),
          child: const Text('Kirim ulang email'),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: _busy ? null : auth.signOut,
          child: const Text('Keluar'),
        ),
      ],
    );
  }
}

/// Email sudah terverifikasi tetapi profil belum dibuat: kirim nama dan kamar.
class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _room;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final pending = ref.read(pendingProfileProvider);
    _name = TextEditingController(text: pending?.name);
    _room = TextEditingController(text: pending?.room);
  }

  @override
  void dispose() {
    _name.dispose();
    _room.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).registerProfile(
            name: _name.text,
            room: _room.text,
          );
      ref.read(pendingProfileProvider.notifier).set(null);
      // Router mengarahkan ke layar "Menunggu persetujuan".
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Lengkapi data',
      subtitle: 'Email terverifikasi. Isi nama dan nomor kamar untuk '
          'mengajukan pendaftaran ke admin.',
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Nama lengkap'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _room,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(labelText: 'Nomor kamar'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nomor kamar wajib diisi'
                    : null,
              ),
              const SizedBox(height: 20),
              BusyButton(
                  label: 'Ajukan pendaftaran',
                  busy: _busy,
                  onPressed: _submit),
              const SizedBox(height: 12),
              TextButton(
                onPressed:
                    _busy ? null : ref.read(authRepositoryProvider).signOut,
                child: const Text('Keluar'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Menunggu persetujuan admin (status pending) atau pendaftaran ditolak.
/// Dokumen profil dipantau real-time; router pindah otomatis saat `active`.
class PendingScreen extends ConsumerWidget {
  const PendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final rejected = user?.status == UserStatus.inactive;
    final theme = Theme.of(context);
    return AuthScaffold(
      title: rejected ? 'Belum dapat disetujui' : 'Menunggu persetujuan admin',
      subtitle: rejected
          ? 'Pendaftaran atau akun Anda belum dapat disetujui. '
              'Hubungi admin kos untuk informasi lebih lanjut.'
          : 'Pendaftaran Anda sudah dikirim. Halaman ini akan terbuka '
              'otomatis setelah admin menyetujui.',
      children: [
        Icon(
          rejected ? Icons.block : Icons.hourglass_top,
          size: 72,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 24),
        if (user != null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.label, style: theme.textTheme.titleMedium),
                if (user.email != null)
                  Text(user.email!, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: ref.read(authRepositoryProvider).signOut,
          child: const Text('Keluar'),
        ),
      ],
    );
  }
}
