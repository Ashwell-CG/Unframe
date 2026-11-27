import 'package:material_ui/material_ui.dart';

/// Unframe theme. The accent is a warm vermilion, used sparingly; surfaces are
/// neutral so user photos stay the loudest thing on screen.
ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFFE4572E),
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surfaceContainerLow,
    ),
  );
}

/// Dark workspace behind the slides.
Color workspaceColor(ColorScheme s) => s.brightness == Brightness.dark
    ? const Color(0xFF17171A)
    : const Color(0xFFE6E6EA);
