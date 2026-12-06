import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/widgets/common.dart';
import '../../data/providers.dart';
import 'auth_widgets.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hide = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final auth = ref.read(authRepositoryProvider);
    _run(() => auth.signIn(email: _email.text, password: _password.text));
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authRepositoryProvider);
    final demo = auth.demoAccounts;
    final theme = Theme.of(context);

    return AuthScaffold(
      title: 'Smart Parcel Box',
      subtitle: 'Masuk untuk meminta PIN dan melihat paket Anda.',
      children: [
        if (demo.isNotEmpty) ...[
          Text('Masuk cepat (akun contoh)', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final a in demo) ...[
            AppCard(
              onTap: _busy ? null : () => _run(() => auth.signInDemo(a.id)),
              child: Row(
                children: [
                  Icon(
                    a.id.contains('admin')
                        ? Icons.admin_panel_settings_outlined
                        : Icons.person_outline,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.title, style: theme.textTheme.titleMedium),
                        Text(a.subtitle, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 16),
        ],
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => (v == null || !v.contains('@'))
                    ? 'Masukkan email yang valid'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: _hide,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Kata sandi',
                  suffixIcon: IconButton(
                    tooltip: _hide ? 'Tampilkan' : 'Sembunyikan',
                    icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.isEmpty) ? 'Masukkan kata sandi' : null,
              ),
              const SizedBox(height: 20),
              BusyButton(label: 'Masuk', busy: _busy, onPressed: _submit),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : () => context.go('/register'),
                child: const Text('Daftar akun baru'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
