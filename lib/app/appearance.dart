import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local presentation preference, intentionally outside the financial ledger.
/// Cloud sync, backup restores and workspace changes cannot alter this choice.
const glassifyPreferenceKey = 'kharcha.appearance.glassify';

final glassifyProvider = AsyncNotifierProvider<GlassifyController, bool>(
  GlassifyController.new,
);

class GlassifyController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(glassifyPreferenceKey) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    if (state.isLoading) return;
    final previous = state;
    state = const AsyncLoading<bool>().copyWithPrevious(previous);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(glassifyPreferenceKey, enabled)) {
        throw StateError('The appearance preference could not be saved.');
      }
      state = AsyncData(enabled);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}
