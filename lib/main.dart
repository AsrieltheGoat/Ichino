import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home_shell.dart';
import 'state/app_controller.dart';
import 'theme/ichino_theme.dart';
import 'widgets/ichino_widgets.dart';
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
  late final ThemeData _lightTheme = IchinoTheme.build(
    brightness: Brightness.light,
  );
  late final ThemeData _darkTheme = IchinoTheme.build(
    brightness: Brightness.dark,
  );
  late String _themeMode;
  late bool _initialized;

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _readControllerState();
    controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant IchinoApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _readControllerState();
      controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _readControllerState() {
    _themeMode = controller.config.themeMode;
    _initialized = controller.initialized;
  }

  /// 只关心主题与初始化状态；冷却倒计时、日志等变化不再重建整个 MaterialApp。
  void _onControllerChanged() {
    final nextTheme = controller.config.themeMode;
    final nextInitialized = controller.initialized;
    if (nextTheme == _themeMode && nextInitialized == _initialized) return;
    setState(() {
      _themeMode = nextTheme;
      _initialized = nextInitialized;
    });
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
    return MaterialApp(
      title: 'Ichino · 2.0.0',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: _materialThemeMode,
      themeAnimationDuration: const Duration(milliseconds: 350),
      themeAnimationCurve: Curves.easeOutCubic,
      builder: (context, child) =>
          WindowFrame(child: child ?? const SizedBox.shrink()),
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
            const IchinoLogo(size: 64),
            const SizedBox(height: 20),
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
