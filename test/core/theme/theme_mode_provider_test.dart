import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/theme/theme_mode_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults to ThemeMode.light when nothing is persisted', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final mode = await container.read(themeModeProvider.future);
    expect(mode, ThemeMode.light);
  });

  test('reads persisted dark theme mode', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'dark'});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final mode = await container.read(themeModeProvider.future);
    expect(mode, ThemeMode.dark);
  });

  test('reads persisted system theme mode', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'system'});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final mode = await container.read(themeModeProvider.future);
    expect(mode, ThemeMode.system);
  });

  test('setThemeMode persists value and updates state', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container.read(themeModeProvider.future);
    await container.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);

    expect(container.read(themeModeProvider).value, ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');

    // Verify a fresh container reads the persisted selection.
    final container2 = ProviderContainer();
    addTearDown(container2.dispose);
    expect(await container2.read(themeModeProvider.future), ThemeMode.dark);

    await container2
        .read(themeModeProvider.notifier)
        .setThemeMode(ThemeMode.system);
    expect(container2.read(themeModeProvider).value, ThemeMode.system);
    expect(prefs.getString('theme_mode'), 'system');
  });
}
