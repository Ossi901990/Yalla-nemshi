// Smaller screens (2026 redesign): each must lay out on every common phone
// size, text-size setting and theme.
//
// Screenshots: `flutter test test/small_screens_test.dart --update-goldens`.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yalla_nemshi/screens/settings_screen.dart';

import 'support/layout_kit.dart';

Widget _screen(String state) => switch (state) {
  _ => const ProviderScope(child: SettingsScreen(withAccountToggles: false)),
};

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  fitGrid(
    screen: 'small',
    states: const ['settings'],
    build: _screen,
    scroll: () => find.byType(Scrollable).first,
  );
}
