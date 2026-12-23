import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:material_symbols_icons/symbols.dart';

class IchinoPalette {
  static const Color blue = Color(0xFF1F4BFF);
  static const Color blueBright = Color(0xFF5C82FF);
  static const Color blueSoft = Color(0xFFDCE6FF);
  static const Color blueDeep = Color(0xFF0B2A8A);
  static const Color ink = Color(0xFF08090C);
}

enum IchinoUiStyle {
  googleEra,
  miuix;

  // Legacy settings store the default style as material.
  static IchinoUiStyle parse(String value) =>
      value.trim().toLowerCase() == 'miuix' ? miuix : googleEra;
}

class IchinoUiStyleScope extends InheritedWidget {
  const IchinoUiStyleScope({
    super.key,
    required this.style,
    required super.child,
  });

  final IchinoUiStyle style;

  static IchinoUiStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IchinoUiStyleScope>()?.style ??
      IchinoUiStyle.googleEra;

  static bool isGoogleEra(BuildContext context) =>
      of(context) == IchinoUiStyle.googleEra;

  @override
  bool updateShouldNotify(IchinoUiStyleScope oldWidget) =>
      style != oldWidget.style;
}

const List<String> _cjkFallback = <String>[
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'PingFang SC',
  'Heiti SC',
  'Noto Sans CJK SC',
  'Source Han Sans SC',
  'sans-serif',
];

TextStyle _style(
  double size,
  FontWeight weight,
  double height, {
  double spacing = 0,
  Color? color,
}) {
  return TextStyle(
    fontFamily: 'Outfit',
    fontFamilyFallback: _cjkFallback,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: spacing,
    color: color,
  );
}

class IchinoTheme {
  static const Color defaultSeed = IchinoPalette.blue;
  static const _eraFont = 'Google Sans Flex';

  static Color colorFromHex(String value) {
    var raw = value.trim();
    if (raw.startsWith('#')) raw = raw.substring(1);
    if (raw.length != 6 || !RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(raw)) {
      return defaultSeed;
    }
    return Color(0xFF000000 | int.parse(raw, radix: 16));
  }

  static String colorToHex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// Monet seed color on Android 12+. Returns null on other platforms, older versions or read failure.
  static Future<Color?> systemAccentColor() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final palette = await DynamicColorPlugin.getCorePalette();
      if (palette == null) return null;
      return Color(palette.primary.get(40));
    } on Object {
      return null;
    }
  }

  static ColorScheme _seededScheme(Brightness brightness, Color seedColor) {
    final generated = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final base = brightness == Brightness.dark ? darkScheme() : lightScheme();
    return base.copyWith(
      primary: generated.primary,
      onPrimary: generated.onPrimary,
      primaryContainer: Color.lerp(
        base.surfaceContainerLow,
        generated.primary,
        brightness == Brightness.dark ? 0.22 : 0.14,
      ),
      onPrimaryContainer: Color.lerp(generated.primary, base.onSurface, 0.38),
      inversePrimary: generated.inversePrimary,
      surfaceTint: generated.primary,
    );
  }

  /// Convert MiuiX colors to a Material [ColorScheme] for consistency across Material widgets.
  static ColorScheme _miuixScheme(Brightness brightness, Color seedColor) {
    final m = miuixColorsFromSeed(
      seed: seedColor,
      paletteStyle: MiuixThemePaletteStyle.tonalSpot,
      dark: brightness == Brightness.dark,
    );
    final base = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
    );
    return base.copyWith(
      primary: m.primary,
      onPrimary: m.onPrimary,
      primaryContainer: m.primaryContainer,
      onPrimaryContainer: m.onPrimaryContainer,
      secondary: m.primary,
      onSecondary: m.onPrimary,
      secondaryContainer: m.tertiaryContainer,
      onSecondaryContainer: m.onTertiaryContainer,
      tertiary: m.tertiaryContainer,
      onTertiary: m.onTertiaryContainer,
      tertiaryContainer: m.tertiaryContainer,
      onTertiaryContainer: m.onTertiaryContainer,
      error: m.error,
      onError: m.onError,
      errorContainer: m.errorContainer,
      onErrorContainer: m.onErrorContainer,
      surface: m.surface,
      onSurface: m.onSurface,
      onSurfaceVariant: m.onSurfaceSecondary,
      surfaceContainerLowest: m.background,
      surfaceContainerLow: m.surfaceContainer,
      surfaceContainer: m.surfaceContainer,
      surfaceContainerHigh: m.surfaceContainerHigh,
      surfaceContainerHighest: m.surfaceContainerHighest,
      outline: m.outline,
      outlineVariant: m.dividerLine,
      inverseSurface: m.onSurface,
      onInverseSurface: m.surface,
      inversePrimary: m.primaryVariant,
      surfaceTint: m.primary,
    );
  }

  static ColorScheme lightScheme({Color seedColor = defaultSeed}) {
    if (seedColor != defaultSeed) {
      return _seededScheme(Brightness.light, seedColor);
    }
    return const ColorScheme.light(
      primary: Color(0xFF0B57D0),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD5E7FF),
      onPrimaryContainer: Color(0xFF073A86),
      secondary: Color(0xFF08754A),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFD2F5E3),
      onSecondaryContainer: Color(0xFF07492E),
      tertiary: Color(0xFF7139B8),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFEDDEFF),
      onTertiaryContainer: Color(0xFF48247C),
      error: Color(0xFFB3261E),
      onError: Colors.white,
      errorContainer: Color(0xFFFFE1DE),
      onErrorContainer: Color(0xFF821611),
      surface: Color(0xFFF1F4F8),
      onSurface: Color(0xFF1B1C1F),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: Color(0xFFF6F8FA),
      surfaceContainerHigh: Color(0xFFEBEFF3),
      surfaceContainerHighest: Color(0xFFE1E5EA),
      onSurfaceVariant: Color(0xFF51555D),
      outline: Color(0xFF737780),
      outlineVariant: Color(0xFFD6DADF),
      inverseSurface: Color(0xFF2C2D31),
      onInverseSurface: Color(0xFFF3F4F7),
      inversePrimary: Color(0xFFA8C7FA),
      surfaceTint: Color(0xFF0B57D0),
    );
  }

  static ColorScheme darkScheme({Color seedColor = defaultSeed}) {
    if (seedColor != defaultSeed) {
      return _seededScheme(Brightness.dark, seedColor);
    }
    return const ColorScheme.dark(
      primary: Color(0xFFA8C7FA),
      onPrimary: Color(0xFF062E68),
      primaryContainer: Color(0xFF203F72),
      onPrimaryContainer: Color(0xFFD6E5FF),
      secondary: Color(0xFF79E4AE),
      onSecondary: Color(0xFF003823),
      secondaryContainer: Color(0xFF134C36),
      onSecondaryContainer: Color(0xFFB7F8D7),
      tertiary: Color(0xFFD4B7FF),
      onTertiary: Color(0xFF351065),
      tertiaryContainer: Color(0xFF4D3178),
      onTertiaryContainer: Color(0xFFEFDEFF),
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF601410),
      errorContainer: Color(0xFF662521),
      onErrorContainer: Color(0xFFFFDAD5),
      surface: Color(0xFF0E0F11),
      onSurface: Color(0xFFF0F1F4),
      surfaceContainerLowest: Color(0xFF141517),
      surfaceContainerLow: Color(0xFF1B1C1F),
      surfaceContainer: Color(0xFF232427),
      surfaceContainerHigh: Color(0xFF2C2D31),
      surfaceContainerHighest: Color(0xFF36383D),
      onSurfaceVariant: Color(0xFFBDC1C8),
      outline: Color(0xFF92959D),
      outlineVariant: Color(0xFF45474D),
      inverseSurface: Color(0xFFE4E6EB),
      onInverseSurface: Color(0xFF25262A),
      inversePrimary: Color(0xFF0B57D0),
      surfaceTint: Color(0xFFA8C7FA),
    );
  }

  static TextTheme textTheme(
    ColorScheme scheme, {
    IchinoUiStyle uiStyle = IchinoUiStyle.googleEra,
  }) {
    final onSurface = scheme.onSurface;
    final onVariant = scheme.onSurfaceVariant;
    if (uiStyle == IchinoUiStyle.googleEra) {
      final text =
          TextTheme(
            displayLarge: _style(60, FontWeight.w500, 1.08, spacing: -1.4),
            displayMedium: _style(48, FontWeight.w500, 1.1, spacing: -1.2),
            displaySmall: _style(38, FontWeight.w500, 1.15, spacing: -0.8),
            headlineLarge: _style(34, FontWeight.w500, 1.2, spacing: -0.6),
            headlineMedium: _style(28, FontWeight.w500, 1.24, spacing: -0.4),
            headlineSmall: _style(24, FontWeight.w500, 1.25),
            titleLarge: _style(20, FontWeight.w500, 1.3),
            titleMedium: _style(16, FontWeight.w500, 1.4),
            titleSmall: _style(14, FontWeight.w500, 1.4),
            bodyLarge: _style(16, FontWeight.w400, 1.5),
            bodyMedium: _style(14, FontWeight.w400, 1.5),
            bodySmall: _style(12, FontWeight.w400, 1.5),
            labelLarge: _style(14, FontWeight.w500, 1.35),
            labelMedium: _style(13, FontWeight.w500, 1.3),
            labelSmall: _style(11, FontWeight.w500, 1.3),
          ).apply(
            fontFamily: _eraFont,
            displayColor: onSurface,
            bodyColor: onSurface,
          );
      return text.copyWith(
        bodySmall: text.bodySmall?.copyWith(color: onVariant),
        labelSmall: text.labelSmall?.copyWith(color: onVariant),
      );
    }
    return TextTheme(
      displayLarge: _style(
        64,
        FontWeight.w800,
        1.02,
        spacing: -2.4,
        color: onSurface,
      ),
      displayMedium: _style(
        48,
        FontWeight.w800,
        1.05,
        spacing: -1.8,
        color: onSurface,
      ),
      displaySmall: _style(
        38,
        FontWeight.w800,
        1.08,
        spacing: -1.2,
        color: onSurface,
      ),
      headlineLarge: _style(
        34,
        FontWeight.w800,
        1.12,
        spacing: -0.9,
        color: onSurface,
      ),
      headlineMedium: _style(
        28,
        FontWeight.w800,
        1.16,
        spacing: -0.7,
        color: onSurface,
      ),
      headlineSmall: _style(
        24,
        FontWeight.w700,
        1.2,
        spacing: -0.4,
        color: onSurface,
      ),
      titleLarge: _style(
        20,
        FontWeight.w700,
        1.28,
        spacing: -0.2,
        color: onSurface,
      ),
      titleMedium: _style(16, FontWeight.w700, 1.35, color: onSurface),
      titleSmall: _style(14, FontWeight.w700, 1.35, color: onSurface),
      bodyLarge: _style(16, FontWeight.w500, 1.6, color: onSurface),
      bodyMedium: _style(14, FontWeight.w500, 1.55, color: onSurface),
      bodySmall: _style(12, FontWeight.w500, 1.5, color: onVariant),
      labelLarge: _style(
        14,
        FontWeight.w700,
        1.2,
        spacing: 0.1,
        color: onSurface,
      ),
      labelMedium: _style(
        12,
        FontWeight.w700,
        1.2,
        spacing: 0.2,
        color: onVariant,
      ),
      labelSmall: _style(
        11,
        FontWeight.w700,
        1.15,
        spacing: 0.4,
        color: onVariant,
      ),
    );
  }

  static ThemeData build({
    required Brightness brightness,
    Color seedColor = defaultSeed,
    IchinoUiStyle uiStyle = IchinoUiStyle.googleEra,
  }) {
    final useMiuix = uiStyle == IchinoUiStyle.miuix;
    final scheme = useMiuix
        ? _miuixScheme(brightness, seedColor)
        : brightness == Brightness.dark
        ? darkScheme(seedColor: seedColor)
        : lightScheme(seedColor: seedColor);
    final text = textTheme(scheme, uiStyle: uiStyle);
    final isDark = brightness == Brightness.dark;
    final inputRadius = useMiuix ? 16.0 : 22.0;
    final OutlinedBorder buttonShape = useMiuix
        ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
        : const StadiumBorder();
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      fontFamily: useMiuix ? 'Outfit' : _eraFont,
      textTheme: text,
      actionIconTheme: useMiuix
          ? null
          : ActionIconThemeData(
              drawerButtonIconBuilder: (_) => const Icon(Symbols.menu_rounded),
              backButtonIconBuilder: (_) =>
                  const Icon(Symbols.arrow_back_rounded),
              closeButtonIconBuilder: (_) => const Icon(Symbols.close_rounded),
            ),
      visualDensity: VisualDensity.standard,
      splashFactory: useMiuix
          ? NoSplash.splashFactory
          : InkSparkle.splashFactory,
    );
    return base.copyWith(
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: useMiuix ? scheme.surfaceContainer : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(useMiuix ? 24 : 26),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        contentPadding: EdgeInsets.symmetric(
          horizontal: useMiuix ? 16 : 18,
          vertical: useMiuix ? 14 : 16,
        ),
        hintStyle: text.bodyMedium?.copyWith(
          color: useMiuix ? scheme.outline : scheme.onSurfaceVariant,
        ),
        labelStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        floatingLabelStyle: text.labelMedium?.copyWith(
          color: scheme.primary,
          fontSize: useMiuix ? null : 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: useMiuix
              ? BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7))
              : BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(0, useMiuix ? 46 : 48),
          padding: EdgeInsets.symmetric(
            horizontal: useMiuix ? 20 : 24,
            vertical: 12,
          ),
          shape: buttonShape,
          textStyle: useMiuix
              ? _style(15, FontWeight.w800, 1.1, spacing: 0.1)
              : text.labelLarge?.copyWith(fontSize: 15),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(0, useMiuix ? 46 : 48),
          padding: EdgeInsets.symmetric(
            horizontal: useMiuix ? 20 : 22,
            vertical: 12,
          ),
          shape: buttonShape,
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: useMiuix
              ? _style(15, FontWeight.w700, 1.1)
              : text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: Size(0, useMiuix ? 40 : 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: useMiuix
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
              : const StadiumBorder(),
          textStyle: useMiuix
              ? _style(14, FontWeight.w700, 1.2)
              : text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: Size.square(useMiuix ? 40 : 44),
          shape: useMiuix
              ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))
              : const StadiumBorder(),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: useMiuix
            ? scheme.surfaceContainerHigh
            : scheme.surfaceContainer,
        selectedColor: scheme.primaryContainer,
        disabledColor: scheme.surfaceContainerHigh.withValues(alpha: 0.5),
        side: BorderSide.none,
        shape: useMiuix
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
            : const StadiumBorder(),
        labelStyle: text.labelMedium,
        secondaryLabelStyle: text.labelMedium?.copyWith(
          color: scheme.onPrimaryContainer,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: 8,
          vertical: useMiuix ? 6 : 8,
        ),
        showCheckmark: false,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        selectedIconTheme: IconThemeData(
          color: scheme.onPrimaryContainer,
          size: 24,
        ),
        unselectedIconTheme: IconThemeData(
          color: scheme.onSurfaceVariant,
          size: 22,
        ),
        selectedLabelTextStyle: text.labelLarge?.copyWith(
          color: scheme.onSurface,
        ),
        unselectedLabelTextStyle: text.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        useIndicator: true,
        indicatorShape: const StadiumBorder(),
        minWidth: 72,
        groupAlignment: -1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: useMiuix ? 72 : 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          final label = useMiuix ? text.labelMedium : text.labelSmall;
          return label?.copyWith(
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
            fontWeight: selected
                ? (useMiuix ? FontWeight.w800 : FontWeight.w600)
                : (useMiuix ? FontWeight.w600 : FontWeight.w400),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(useMiuix ? 16 : 20),
        ),
        elevation: 4,
        insetPadding: const EdgeInsets.all(16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: useMiuix
            ? scheme.surfaceContainer
            : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(useMiuix ? 28 : 32),
        ),
        titleTextStyle: text.headlineSmall,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: useMiuix
            ? scheme.surfaceContainer
            : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(useMiuix ? 28 : 36),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.55),
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        linearMinHeight: useMiuix ? 8 : 6,
        borderRadius: BorderRadius.circular(8),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(useMiuix ? 16 : 12),
        ),
        textStyle: text.bodySmall?.copyWith(color: scheme.onInverseSurface),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbVisibility: WidgetStateProperty.all(false),
        radius: const Radius.circular(8),
        thumbColor: WidgetStateProperty.all(scheme.outlineVariant),
        thickness: WidgetStateProperty.all(6),
      ),
      extensions: <ThemeExtension<dynamic>>[
        if (useMiuix)
          IchinoExtra(
            hero: isDark ? const Color(0xFF04060A) : IchinoPalette.ink,
            heroAccent: Color.lerp(
              seedColor,
              Colors.white,
              isDark ? 0.55 : 0.35,
            )!,
            heroMint: Color.lerp(seedColor, Colors.white, isDark ? 0.7 : 0.55)!,
            heroLemon: Color.lerp(seedColor, Colors.white, 0.8)!,
            heroText: const Color(0xFFF5F8FF),
          )
        else
          IchinoExtra(
            hero: scheme.surfaceContainerLow,
            heroAccent: scheme.primary,
            heroMint: scheme.secondary,
            heroLemon: isDark
                ? const Color(0xFFFFD477)
                : const Color(0xFF805000),
            heroText: scheme.onSurface,
          ),
      ],
    );
  }

  /// Give MiuiX widgets the same theme color and brightness as Google Era.
  static MiuixThemeData miuix({
    required Brightness brightness,
    Color seedColor = defaultSeed,
  }) {
    return MiuixThemeData(
      colors: miuixColorsFromSeed(
        seed: seedColor,
        paletteStyle: MiuixThemePaletteStyle.tonalSpot,
        dark: brightness == Brightness.dark,
      ),
      textStyles: defaultTextStyles(),
      brightness: brightness,
    );
  }
}

@immutable
class IchinoExtra extends ThemeExtension<IchinoExtra> {
  const IchinoExtra({
    required this.hero,
    required this.heroAccent,
    required this.heroMint,
    required this.heroLemon,
    required this.heroText,
  });

  final Color hero;
  final Color heroAccent;
  final Color heroMint;
  final Color heroLemon;
  final Color heroText;

  @override
  IchinoExtra copyWith({
    Color? hero,
    Color? heroAccent,
    Color? heroMint,
    Color? heroLemon,
    Color? heroText,
  }) {
    return IchinoExtra(
      hero: hero ?? this.hero,
      heroAccent: heroAccent ?? this.heroAccent,
      heroMint: heroMint ?? this.heroMint,
      heroLemon: heroLemon ?? this.heroLemon,
      heroText: heroText ?? this.heroText,
    );
  }

  @override
  IchinoExtra lerp(covariant IchinoExtra? other, double t) {
    if (other == null) return this;
    return IchinoExtra(
      hero: Color.lerp(hero, other.hero, t)!,
      heroAccent: Color.lerp(heroAccent, other.heroAccent, t)!,
      heroMint: Color.lerp(heroMint, other.heroMint, t)!,
      heroLemon: Color.lerp(heroLemon, other.heroLemon, t)!,
      heroText: Color.lerp(heroText, other.heroText, t)!,
    );
  }
}
