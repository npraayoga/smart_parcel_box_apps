import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/notifications/notification_sync.dart';
import 'router/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  // Mode mock (bawaan) tidak memanggil Firebase.initializeApp. Mode firebase
  // membaca konfigurasi dari google-services.json (Android).
  if (AppConfig.dataSource == DataSource.firebase) {
    await Firebase.initializeApp();
  }
  runApp(const ProviderScope(child: SmartParcelApp()));
}

class SmartParcelApp extends ConsumerWidget {
  const SmartParcelApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Aktif hanya pada mode firebase (token FCM + pesan masuk).
    ref.watch(notificationSyncProvider);
    return MaterialApp.router(
      scaffoldMessengerKey: rootMessengerKey,
      title: 'Smart Parcel Box',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('id'),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
