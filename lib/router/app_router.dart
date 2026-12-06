import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/common.dart';
import '../data/models/models.dart';
import '../data/providers.dart';
import '../features/admin/approvals_screen.dart';
import '../features/admin/box_screen.dart';
import '../features/admin/residents_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/onboarding_screens.dart';
import '../features/auth/register_screen.dart';
import '../features/history/activity_screen.dart';
import '../features/history/packages_screen.dart';
import '../features/home/home_screen.dart';
import '../features/pin/pin_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/adaptive_shell.dart';

const _residentPaths = {'/home', '/packages', '/activity', '/pin', '/settings'};

/// Redirect berdasarkan sesi: belum masuk → login; email belum verifikasi →
/// verifikasi; profil belum ada → lengkapi; pending/inactive → menunggu;
/// active → beranda sesuai peran. Peran lain tidak boleh masuk area bukan miliknya.
String? redirectFor(AsyncValue<Session?> async, String loc) {
  if (!async.hasValue) {
    return loc == '/splash' ? null : '/splash';
  }
  final session = async.value;
  final String target;
  if (session == null) {
    target = loc == '/register' ? '/register' : '/login';
  } else if (!session.emailVerified) {
    target = '/verify-email';
  } else if (session.profile == null) {
    target = '/complete-profile';
  } else if (!session.profile!.isActive) {
    target = '/pending';
  } else if (session.profile!.isAdmin) {
    target = (loc.startsWith('/admin') || loc == '/settings')
        ? loc
        : '/admin/approvals';
  } else {
    target = _residentPaths.contains(loc) ? loc : '/home';
  }
  return target == loc ? null : target;
}

final routerProvider = Provider<GoRouter>((ref) {
  // Memicu evaluasi ulang redirect setiap sesi berubah.
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) =>
        redirectFor(ref.read(sessionProvider), state.uri.path),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/verify-email', builder: (_, _) => const VerifyEmailScreen()),
      GoRoute(
          path: '/complete-profile',
          builder: (_, _) => const CompleteProfileScreen()),
      GoRoute(path: '/pending', builder: (_, _) => const PendingScreen()),
      GoRoute(path: '/pin', builder: (_, _) => const PinScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),

      // Penghuni
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AdaptiveShell(
          navigationShell: shell,
          items: const [
            NavItem(
                label: 'Beranda',
                icon: Icons.home_outlined,
                selectedIcon: Icons.home),
            NavItem(
                label: 'Paket',
                icon: Icons.inventory_2_outlined,
                selectedIcon: Icons.inventory_2),
            NavItem(
                label: 'Aktivitas',
                icon: Icons.history,
                selectedIcon: Icons.history_toggle_off),
          ],
        ),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/packages', builder: (_, _) => const PackagesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/activity', builder: (_, _) => const ActivityScreen()),
          ]),
        ],
      ),

      // Admin
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _AdminShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/admin/approvals',
                builder: (_, _) => const ApprovalsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/admin/residents',
                builder: (_, _) => const ResidentsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/admin/box', builder: (_, _) => const BoxScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/admin/settings',
                builder: (_, _) => const SettingsScreen(embedded: true)),
          ]),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Cangkang admin: lencana jumlah pendaftar menunggu pada tab Persetujuan.
class _AdminShell extends ConsumerWidget {
  const _AdminShell({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(residentsProvider.select((v) =>
        (v.value ?? const <AppUser>[])
            .where((u) => u.status == UserStatus.pending)
            .length));
    return AdaptiveShell(
      navigationShell: shell,
      items: [
        NavItem(
          label: 'Persetujuan',
          icon: Icons.how_to_reg_outlined,
          selectedIcon: Icons.how_to_reg,
          badge: pending,
        ),
        const NavItem(
            label: 'Penghuni',
            icon: Icons.people_outline,
            selectedIcon: Icons.people),
        const NavItem(
            label: 'Kotak',
            icon: Icons.inbox_outlined,
            selectedIcon: Icons.inbox),
        const NavItem(
            label: 'Pengaturan',
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings),
      ],
    );
  }
}

/// Layar tunggu saat sesi dimuat. Bila gagal (mis. profil tidak terbaca),
/// tampilkan galat dengan pilihan coba lagi atau keluar, bukan memutar terus.
class _SplashScreen extends ConsumerWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return Scaffold(
      body: session.hasError && !session.hasValue
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ErrorView(
                  error: session.error!,
                  onRetry: () => ref.invalidate(sessionProvider),
                ),
                TextButton(
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
                  child: const Text('Keluar'),
                ),
              ],
            )
          : const LoadingView(),
    );
  }
}
