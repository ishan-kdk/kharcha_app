import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharcha/app/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Glassify defaults on and persists across fresh providers', () async {
    SharedPreferences.setMockInitialValues({});
    final first = ProviderContainer();
    expect(await first.read(glassifyProvider.future), isTrue);

    await first.read(glassifyProvider.notifier).setEnabled(false);
    expect(first.read(glassifyProvider).requireValue, isFalse);
    expect(
      (await SharedPreferences.getInstance()).getBool(glassifyPreferenceKey),
      isFalse,
    );
    first.dispose();

    final restarted = ProviderContainer();
    expect(await restarted.read(glassifyProvider.future), isFalse);
    await restarted.read(glassifyProvider.notifier).setEnabled(true);
    expect(restarted.read(glassifyProvider).requireValue, isTrue);
    restarted.dispose();

    final restartedAgain = ProviderContainer();
    expect(await restartedAgain.read(glassifyProvider.future), isTrue);
    restartedAgain.dispose();
  });
}
