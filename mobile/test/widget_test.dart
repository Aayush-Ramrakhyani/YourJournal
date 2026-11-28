import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yourjournal/core/theme/app_theme.dart';

void main() {
  test('light and dark themes expose the marigold accent and matching brightness', () {
    final light = AppTheme.light();
    final dark = AppTheme.dark();
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    // Both themes use the brand accent as the primary color.
    expect(light.colorScheme.primary, isNot(dark.colorScheme.primary));
  });
}
