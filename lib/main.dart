import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_miuix/miuix.dart';

import 'models/app_config.dart';
import 'screens/home_shell.dart';
import 'state/app_controller.dart';
import 'theme/ichino_theme.dart';
import 'widgets/keyboard_dismiss.dart';
import 'widgets/window_frame.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final frame = initWindowFrame();
  final controller = AppController();
  await controller.init();
  await frame;
  runApp(IchinoApp(controller: controller));
}

class IchinoApp extends StatefulWidget {
  const IchinoApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<IchinoApp> createState() => _IchinoAppState();
}

class _IchinoAppState extends State<IchinoApp> {
  late String _themeMode;
  late String _themeColor;
  late String _uiStyle;
  late bool _initialized;
  Color? _monetSeed;

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _readControllerState();
    controller.addListener(_onControllerChanged);
    _syncSystemColor();
  }

  @override
  void didUpdateWidget(covariant IchinoApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _readControllerState();
      controller.addListener(_onControllerChanged);
      _syncSystemColor();
    }
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _readControllerState() {
    _themeMode = controller.config.themeMode;
    _themeColor = controller.config.themeColor;
    _uiStyle = controller.config.uiStyle;
    _initialized = controller.initialized;
  }

  /// Rebuild MaterialApp only for theme or initialization changes, ignoring cooldown ticks and logs.
  void _onControllerChanged() {
    final nextTheme = controller.config.themeMode;
    final nextColor = controller.config.themeColor;
    final nextStyle = controller.config.uiStyle;
    final nextInitialized = controller.initialized;
    if (nextTheme == _themeMode &&
        nextColor == _themeColor &&
        nextStyle == _uiStyle &&
        nextInitialized == _initialized) {
      return;
    }
    final colorChanged = nextColor != _themeColor;
    setState(() {
      _themeMode = nextTheme;
      _themeColor = nextColor;
      _uiStyle = nextStyle;
      _initialized = nextInitialized;
    });
    if (colorChanged) _syncSystemColor();
  }

  Future<void> _syncSystemColor() async {
    if (_themeColor != AppConfig.systemThemeColor) {
      if (_monetSeed != null) {
        setState(() => _monetSeed = null);
      }
      return;
    }
    final accent = await IchinoTheme.systemAccentColor();
    if (!mounted || _themeColor != AppConfig.systemThemeColor) return;
    setState(() => _monetSeed = accent);
  }

  ThemeMode get _materialThemeMode {
    switch (_themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    final seedColor = _themeColor == AppConfig.systemThemeColor
        ? (_monetSeed ?? IchinoTheme.defaultSeed)
        : IchinoTheme.colorFromHex(_themeColor);
    final uiStyle = IchinoUiStyle.parse(_uiStyle);
    final lightTheme = IchinoTheme.build(
      brightness: Brightness.light,
      seedColor: seedColor,
      uiStyle: uiStyle,
    );
    final darkTheme = IchinoTheme.build(
      brightness: Brightness.dark,
      seedColor: seedColor,
      uiStyle: uiStyle,
    );
    final themeMode = _materialThemeMode;
    return MaterialApp(
      title: 'Ichino · 2.0.0',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 350),
      themeAnimationCurve: Curves.easeOutCubic,
      builder: (context, child) {
        final platformBrightness =
            MediaQuery.maybeOf(context)?.platformBrightness ??
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final brightness = switch (themeMode) {
          ThemeMode.light => Brightness.light,
          ThemeMode.dark => Brightness.dark,
          ThemeMode.system => platformBrightness,
        };
        return IchinoUiStyleScope(
          style: uiStyle,
          child: MiuixTheme(
            data: IchinoTheme.miuix(
              brightness: brightness,
              seedColor: seedColor,
            ),
            child: KeyboardDismissOnTap(
              child: WindowFrame(child: child ?? const SizedBox.shrink()),
            ),
          ),
        );
      },
      locale: const Locale('zh', 'CN'),
      supportedLocales: const <Locale>[Locale('zh', 'CN'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: _initialized
          ? HomeShell(controller: controller)
          : _BootstrapScreen(controller: controller),
    );
  }
}

class _BootstrapScreen extends StatelessWidget {
  const _BootstrapScreen({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('Ichino 2.0.0', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 10),
            SizedBox(
              width: 180,
              child: LinearProgressIndicator(
                value: controller.initialized ? 1 : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
