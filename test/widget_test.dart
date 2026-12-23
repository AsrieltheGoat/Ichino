import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/main.dart';
import 'package:ichino/services/song_alias_service.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSongAliasService extends SongAliasService {
  @override
  Future<Map<int, List<String>>> fetch() async => <int, List<String>>{
    8: <String>['别名真爱'],
  };
}

Future<AppController> bootController() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final controller = AppController();
  await controller.init();
  return controller;
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 650));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('desktop shell navigates between feature pages', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);

    expect(find.text('Ichino'), findsWidgets);
    expect(find.text('Fine-tune today’s stage.'), findsNothing);
    expect(find.text('Log in to get started.'), findsOneWidget);
    expect(find.text('First time? Follow the beat.'), findsNothing);
    expect(find.text('Connection and account'), findsNothing);
    expect(find.text('Fetch PowerOn information'), findsNothing);
    expect(find.text('Edit settings'), findsNothing);
    expect(find.byIcon(Symbols.home_rounded), findsWidgets);
    expect(find.byIcon(Symbols.card_giftcard_rounded), findsWidgets);
    expect(find.byType(AnimatedSwitcher), findsWidgets);
    expect(find.text('Server and transport encryption'), findsNothing);
    expect(find.text('Chime'), findsNothing);

    await tester.tap(find.text('Settings').first);
    await settle(tester);
    expect(find.text('Server and transport encryption'), findsOneWidget);
    expect(find.text('Chime'), findsNothing);
    expect(find.text('Import settings'), findsOneWidget);
    expect(find.text('Export settings'), findsOneWidget);
    expect(find.text('Save settings'), findsNothing);
    final obfField = find.widgetWithText(TextField, 'ObfuscateParam');
    await tester.ensureVisible(obfField);
    await tester.enterText(obfField, 'AUTO1234');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(controller.config.obfuscateParam, 'AUTO1234');

    await tester.tap(find.text('OPT Workshop').first);
    await settle(tester);
    expect(find.text('Download and extract'), findsOneWidget);
    expect(find.text('Workflow'), findsNothing);
    expect(find.text('References and notes'), findsNothing);

    await tester.tap(find.text('Extras').first);
    await settle(tester);
    expect(find.text('Send song gifts'), findsWidgets);

    await tester.tap(find.text('Song Search'));
    await settle(tester);
    expect(find.text('Search by title, alias, ID or chart constant'), findsOneWidget);

    await tester.tap(find.text('Unlock Songs').first);
    await settle(tester);
    expect(find.textContaining('New in Circle'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('settings changes theme color and opens the MiuiX picker', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);

    await tester.tap(find.text('Settings').first);
    await settle(tester);

    final purple = find.byTooltip('Purple');
    await tester.ensureVisible(purple);
    await tester.pump();
    await tester.tap(purple);
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump();
    expect(controller.config.themeColor, '#7C4DFF');

    final custom = find.text('Custom');
    await tester.ensureVisible(custom);
    await tester.pump();
    await tester.tap(custom);
    await tester.pumpAndSettle();
    expect(find.text('Custom theme color'), findsOneWidget);
    expect(find.byType(MiuixColorPicker), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(MiuixColorPicker), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('settings switches between Google Era and MiuiX UI styles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);
    expect(find.byType(MiuixCard), findsNothing);

    await tester.tap(find.text('Settings').first);
    await settle(tester);

    final miuixChip = find.widgetWithText(ChoiceChip, 'MiuiX');
    await tester.ensureVisible(miuixChip);
    await tester.pump();
    await tester.tap(miuixChip);
    await tester.pumpAndSettle();

    expect(controller.config.uiStyle, 'miuix');
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.byType(MiuixCard), findsWidgets);

    final eraChip = find.widgetWithText(ChoiceChip, 'Google Era');
    expect(eraChip.hitTestable(), findsOneWidget);
    await tester.tap(eraChip);
    await tester.pumpAndSettle();

    expect(controller.config.uiStyle, 'material');
    expect(find.byIcon(Symbols.home_rounded), findsOneWidget);
    expect(tester.widget<ChoiceChip>(eraChip).selected, isTrue);
    expect(find.byType(MiuixCard), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('mobile shell uses MiuiX navigation in MiuiX style', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(() async {
      final result = await bootController();
      await result.updateConfig(result.config.copyWith(uiStyle: 'miuix'));
      return result;
    }))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);

    expect(find.byType(MiuixNavigationBar), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(MiuixCard), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('mobile settings theme color dialog fits without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);

    await tester.tap(find.text('More').last);
    await settle(tester);
    final settingsItem = find.text('Settings').last;
    await tester.ensureVisible(settingsItem);
    await tester.tap(settingsItem);
    await settle(tester);

    final custom = find.text('Custom');
    await tester.ensureVisible(custom);
    await tester.pump();
    await tester.tap(custom);
    await tester.pumpAndSettle();
    expect(find.text('Custom theme color'), findsOneWidget);
    expect(find.byType(MiuixColorPicker), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('song search matches aliases', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final result = AppController(songAliasService: _FakeSongAliasService());
      await result.init();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return result;
    }))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);
    expect(controller.songAliases[8], <String>['别名真爱']);

    await tester.tap(find.text('Unlock Songs').first);
    await settle(tester);
    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          (widget.decoration?.hintText?.contains('alias') ?? false),
    );
    expect(search, findsOneWidget);
    await tester.enterText(search, '别名真爱');
    await settle(tester);
    expect(find.text('True Love Song'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('delete score song picker matches aliases', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final result = AppController(songAliasService: _FakeSongAliasService());
      await result.init();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return result;
    }))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);
    expect(controller.songAliases[8], <String>['别名真爱']);

    await tester.tap(find.text('Rating & Scores').first);
    await settle(tester);
    await tester.ensureVisible(find.text('Choose song'));
    await tester.pump();
    await tester.tap(find.text('Choose song'));
    await tester.pumpAndSettle();

    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          (widget.decoration?.hintText?.contains('alias') ?? false),
    );
    expect(search, findsOneWidget);
    await tester.enterText(search, '别名真爱');
    await tester.pump();
    expect(find.text('True Love Song'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('rating edit uses a single combined input', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);
    await tester.tap(find.text('Rating & Scores').first);
    await settle(tester);

    expect(find.widgetWithText(TextField, 'Rating'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Player rating'), findsNothing);
    expect(find.widgetWithText(TextField, 'Preview rating'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('mobile shell shows bottom navigation and core dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Fine-tune today’s stage.'), findsNothing);
    expect(find.text('Log in to get started.'), findsOneWidget);
    expect(find.text('Overview'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('More').last);
    await settle(tester);
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('Travel Partners'), findsWidgets);

    await tester.tap(find.text('Song Search'));
    await settle(tester);
    expect(find.text('Search by title, alias, ID or chart constant'), findsOneWidget);
    expect(find.byType(Drawer), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('mobile ticket and collection forms fit without overlap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);

    await tester.tap(find.text('Tickets').last);
    await settle(tester);
    expect(find.text('Regular tickets'), findsOneWidget);
    expect(find.text('1 at a time'), findsOneWidget);
    expect(find.text('Send'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Collectibles').last);
    await settle(tester);
    expect(find.text('Grant collectible'), findsOneWidget);
    expect(find.text('Quantity to grant'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('about page declares GPL-3.0 and LXNS resource attribution', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);

    await tester.tap(find.text('About').first);
    await settle(tester);
    final commit = await tester.runAsync(
      () => rootBundle.loadString('assets/commit.txt'),
    );
    await tester.pump();

    expect(find.text('About Ichino'), findsOneWidget);
    expect(commit, matches(RegExp(r'^(?:[0-9a-f]{6}|—)$')));
    expect(find.text('Commit $commit'), findsOneWidget);
    expect(find.textContaining('free and open source'), findsWidgets);
    expect(find.textContaining('licensed under GPL-3.0'), findsWidgets);
    expect(find.textContaining('GPL-3.0'), findsWidgets);
    expect(find.textContaining('LXNS'), findsWidgets);
    expect(find.textContaining('Player icons and song aliases come from LXNS'), findsOneWidget);
    expect(find.text('GitHub repository'), findsOneWidget);
    expect(find.text('https://github.com/illusionobj/Ichino'), findsOneWidget);
    expect(find.byTooltip('Open GitHub repository'), findsOneWidget);
    expect(find.text('View license summary'), findsOneWidget);

    await tester.tap(find.text('View license summary'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('GPL-3.0 license summary'), findsOneWidget);
    expect(find.textContaining('For the full terms, see LICENSE'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('GPL-3.0 license summary'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('mobile drawer opens the about page without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync(bootController))!;
    await tester.pumpWidget(IchinoApp(controller: controller));
    await settle(tester);

    await tester.tap(find.text('More').last);
    await settle(tester);
    final aboutItem = find.text('About').last;
    await tester.ensureVisible(aboutItem);
    await tester.tap(aboutItem);
    await settle(tester);
    await settle(tester);

    expect(find.text('About Ichino'), findsOneWidget);
    expect(find.textContaining('LXNS'), findsWidgets);
    expect(find.textContaining('free and open source'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
