import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_config.dart';

const _kPinSource = 'dev_pin_source';
const _kApiBase = 'dev_api_base';

/// Pengaturan "Mode demo / pengembang". Bukan rahasia, aman di shared_preferences.
class DevSettings {
  const DevSettings({required this.pinSource, required this.apiBase});

  final PinSource pinSource;
  final String apiBase;

  DevSettings copyWith({PinSource? pinSource, String? apiBase}) => DevSettings(
        pinSource: pinSource ?? this.pinSource,
        apiBase: apiBase ?? this.apiBase,
      );
}

class DevSettingsNotifier extends Notifier<DevSettings> {
  @override
  DevSettings build() {
    _load();
    return DevSettings(
      pinSource: AppConfig.pinSource,
      apiBase: AppConfig.apiBase,
    );
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final source = prefs.getString(_kPinSource);
    final base = prefs.getString(_kApiBase);
    state = DevSettings(
      pinSource: source == null
          ? state.pinSource
          : (source == 'demoServer' ? PinSource.demoServer : PinSource.mock),
      apiBase: base ?? state.apiBase,
    );
  }

  Future<void> setPinSource(PinSource source) async {
    state = state.copyWith(pinSource: source);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPinSource, source.name);
  }

  Future<void> setApiBase(String url) async {
    final value = url.trim();
    if (value.isEmpty) return;
    state = state.copyWith(apiBase: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kApiBase, value);
  }
}

final devSettingsProvider =
    NotifierProvider<DevSettingsNotifier, DevSettings>(DevSettingsNotifier.new);
