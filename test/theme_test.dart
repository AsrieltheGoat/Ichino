import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/app_config.dart';
import 'package:ichino/theme/ichino_theme.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('custom seed color drives both Material and MiuiX themes', () {
    const seed = Color(0xFF7C4DFF);
    final light = IchinoTheme.build(
      brightness: Brightness.light,
      seedColor: seed,
    );
    final dark = IchinoTheme.build(
      brightness: Brightness.dark,
      seedColor: seed,
    );
    final defaultLight = IchinoTheme.build(brightness: Brightness.light);

    expect(light.colorScheme.primary, isNot(defaultLight.colorScheme.primary));
    expect(dark.brightness, Brightness.dark);
    expect(dark.colorScheme.surface, IchinoTheme.darkScheme().surface);
    expect(IchinoTheme.colorToHex(seed), '#7C4DFF');
    expect(IchinoTheme.colorFromHex('#7c4dff'), seed);

    final miuix = IchinoTheme.miuix(
      brightness: Brightness.light,
      seedColor: seed,
    );
    final expected = miuixColorsFromSeed(
      seed: seed,
      paletteStyle: MiuixThemePaletteStyle.tonalSpot,
      dark: false,
    );
    expect(miuix.brightness, Brightness.light);
    expect(miuix.colors.primary, expected.primary);
    expect(
      miuix.colors.primary,
      isNot(IchinoTheme.miuix(brightness: Brightness.light).colors.primary),
    );
  });

  test('MiuiX UI style derives Material colors and component shapes', () {
    const seed = Color(0xFF7C4DFF);
    final miuixTheme = IchinoTheme.build(
      brightness: Brightness.light,
      seedColor: seed,
      uiStyle: IchinoUiStyle.miuix,
    );
    final materialTheme = IchinoTheme.build(
      brightness: Brightness.light,
      seedColor: seed,
    );
    final expected = miuixColorsFromSeed(
      seed: seed,
      paletteStyle: MiuixThemePaletteStyle.tonalSpot,
      dark: false,
    );
    expect(miuixTheme.colorScheme.primary, expected.primary);
    expect(miuixTheme.colorScheme.secondary, expected.primary);
    expect(
      miuixTheme.colorScheme.primary,
      isNot(materialTheme.colorScheme.primary),
    );
    expect(
      miuixTheme.filledButtonTheme.style?.shape?.resolve(<WidgetState>{}),
      isA<RoundedRectangleBorder>(),
    );
    expect(
      materialTheme.filledButtonTheme.style?.shape?.resolve(<WidgetState>{}),
      isA<StadiumBorder>(),
    );
  });

  test('MiuiX Material color pairs keep readable contrast', () {
    for (final brightness in <Brightness>[Brightness.light, Brightness.dark]) {
      final scheme = IchinoTheme.build(
        brightness: brightness,
        uiStyle: IchinoUiStyle.miuix,
      ).colorScheme;
      final pairs = <String, (Color, Color)>{
        'primary': (scheme.primary, scheme.onPrimary),
        'secondary': (scheme.secondary, scheme.onSecondary),
        'secondary container': (
          scheme.secondaryContainer,
          scheme.onSecondaryContainer,
        ),
        'tertiary': (scheme.tertiary, scheme.onTertiary),
        'tertiary container': (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
        ),
        'error container': (scheme.errorContainer, scheme.onErrorContainer),
      };
      for (final entry in pairs.entries) {
        final ratio = _contrastRatio(entry.value.$1, entry.value.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(3.0),
          reason: '${entry.key} contrast $ratio in $brightness',
        );
      }
    }
  });

  test('AppConfig normalizes and persists hex and system theme colors', () {
    expect(AppConfig.normalizeThemeColor('7c4dff'), '#7C4DFF');
    expect(AppConfig.normalizeThemeColor('#abc'), AppConfig.defaultThemeColor);
    expect(AppConfig.normalizeThemeColor('SYSTEM'), AppConfig.systemThemeColor);

    final config = const AppConfig(
      themeMode: 'dark',
      themeColor: '#7C4DFF',
    ).copyWith(themeColor: AppConfig.systemThemeColor);
    final restored = AppConfig.fromJson(config.toJson());
    expect(restored.themeMode, 'dark');
    expect(restored.themeColor, AppConfig.systemThemeColor);

    final invalid = AppConfig.fromJson(<String, dynamic>{
      ...config.toJson(),
      'themeColor': 'not-a-color',
    });
    expect(invalid.themeColor, AppConfig.defaultThemeColor);

    expect(AppConfig.normalizeUiStyle('MIUIX'), 'miuix');
    expect(AppConfig.normalizeUiStyle('unknown'), AppConfig.defaultUiStyle);
    final styled = AppConfig.fromJson(<String, dynamic>{
      ...config.toJson(),
      'uiStyle': 'miuix',
    });
    expect(styled.uiStyle, 'miuix');
    expect(AppConfig.fromJson(styled.toJson()).uiStyle, 'miuix');
  });

  test('Monet system accent is not exposed on non-Android platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(await IchinoTheme.systemAccentColor(), isNull);
  });
}
