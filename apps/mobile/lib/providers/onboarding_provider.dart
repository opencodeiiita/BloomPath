import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/providers/theme_provider.dart';

/// Tracks whether the user has completed onboarding, persisted in prefs.
class OnboardingCompleteNotifier extends Notifier<bool> {
  static const String storageKey = 'bloompath_onboarding_complete';

  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs?.getBool(storageKey) ?? false;
  }

  Future<void> complete() async {
    state = true;
    final prefs =
        ref.read(sharedPreferencesProvider) ??
        await SharedPreferences.getInstance();
    await prefs.setBool(storageKey, true);
  }
}

final onboardingCompleteProvider =
    NotifierProvider<OnboardingCompleteNotifier, bool>(
      OnboardingCompleteNotifier.new,
    );
