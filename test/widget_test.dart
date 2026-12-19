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
    expect(find.text('把今天的舞台，调到最顺手。'), findsNothing);
    expect(find.text('登录后开始。'), findsOneWidget);
    expect(find.text('第一次使用？跟着节奏来。'), findsNothing);
    expect(find.text('连接与账号'), findsNothing);
    expect(find.text('PowerOn 信息获取'), findsNothing);
    expect(find.text('编辑设置'), findsNothing);
    expect(find.byIcon(Symbols.home_rounded), findsWidgets);
    expect(find.byIcon(Symbols.card_giftcard_rounded), findsWidgets);
    expect(find.byType(AnimatedSwitcher), findsWidgets);
    expect(find.text('服务器与传输加密'), findsNothing);
    expect(find.text('Chime'), findsNothing);

    await tester.tap(find.text('设置').first);
    await settle(tester);
    expect(find.text('服务器与传输加密'), findsOneWidget);
    expect(find.text('Chime'), findsNothing);
    expect(find.text('导入配置'), findsOneWidget);
    expect(find.text('导出配置'), findsOneWidget);
    expect(find.text('保存设置'), findsNothing);
    final obfField = find.widgetWithText(TextField, 'ObfuscateParam');
    await tester.ensureVisible(obfField);
    await tester.enterText(obfField, 'AUTO1234');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(controller.config.obfuscateParam, 'AUTO1234');

    await tester.tap(find.text('OPT 工坊').first);
    await settle(tester);
    expect(find.text('下载并自动解包'), findsOneWidget);
    expect(find.text('处理流程'), findsNothing);
    expect(find.text('参考与说明'), findsNothing);

    await tester.tap(find.text('娱乐功能').first);
    await settle(tester);
    expect(find.text('发送礼物歌曲'), findsWidgets);

    await tester.tap(find.text('数据查询'));
    await settle(tester);
    expect(find.text('搜索曲名、别名、ID 或定数'), findsOneWidget);

    await tester.tap(find.text('歌曲解锁').first);
    await settle(tester);
    expect(find.textContaining('本版本更新歌曲(Circle)'), findsOneWidget);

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

    await tester.tap(find.text('设置').first);
    await settle(tester);

    final purple = find.byTooltip('紫色');
    await tester.ensureVisible(purple);
    await tester.pump();
    await tester.tap(purple);
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump();
    expect(controller.config.themeColor, '#7C4DFF');

    final custom = find.text('自定义');
    await tester.ensureVisible(custom);
    await tester.pump();
    await tester.tap(custom);
    await tester.pumpAndSettle();
    expect(find.text('自定义主题色'), findsOneWidget);
    expect(find.byType(MiuixColorPicker), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('取消'));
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

    await tester.tap(find.text('设置').first);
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

    await tester.tap(find.text('更多').last);
    await settle(tester);
    final settingsItem = find.text('设置').last;
    await tester.ensureVisible(settingsItem);
    await tester.tap(settingsItem);
    await settle(tester);

    final custom = find.text('自定义');
    await tester.ensureVisible(custom);
    await tester.pump();
    await tester.tap(custom);
    await tester.pumpAndSettle();
    expect(find.text('自定义主题色'), findsOneWidget);
    expect(find.byType(MiuixColorPicker), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('取消'));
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

    await tester.tap(find.text('歌曲解锁').first);
    await settle(tester);
    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          (widget.decoration?.hintText?.contains('别名') ?? false),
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

    await tester.tap(find.text('Rating & 成绩').first);
    await settle(tester);
    await tester.ensureVisible(find.text('选歌'));
    await tester.pump();
    await tester.tap(find.text('选歌'));
    await tester.pumpAndSettle();

    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          (widget.decoration?.hintText?.contains('别名') ?? false),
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
    await tester.tap(find.text('Rating & 成绩').first);
    await settle(tester);

    expect(find.widgetWithText(TextField, 'Rating'), findsOneWidget);
    expect(find.widgetWithText(TextField, '玩家 Rating'), findsNothing);
    expect(find.widgetWithText(TextField, '预览 Rating'), findsNothing);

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
    expect(find.text('把今天的舞台，调到最顺手。'), findsNothing);
    expect(find.text('登录后开始。'), findsOneWidget);
    expect(find.text('总览'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('更多').last);
    await settle(tester);
    expect(find.text('设置'), findsWidgets);
    expect(find.text('旅行伙伴'), findsWidgets);

    await tester.tap(find.text('数据查询'));
    await settle(tester);
    expect(find.text('搜索曲名、别名、ID 或定数'), findsOneWidget);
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

    await tester.tap(find.text('票据').last);
    await settle(tester);
    expect(find.text('普通票据'), findsOneWidget);
    expect(find.text('每次 1 张'), findsOneWidget);
    expect(find.text('发送'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('收藏品').last);
    await settle(tester);
    expect(find.text('发放收藏品'), findsOneWidget);
    expect(find.text('发放数量'), findsOneWidget);
    expect(find.text('发送'), findsOneWidget);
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

    await tester.tap(find.text('关于').first);
    await settle(tester);
    final commit = await tester.runAsync(
      () => rootBundle.loadString('assets/commit.txt'),
    );
    await tester.pump();

    expect(find.text('关于 Ichino'), findsOneWidget);
    expect(commit, matches(RegExp(r'^(?:[0-9a-f]{6}|—)$')));
    expect(find.text('Commit $commit'), findsOneWidget);
    expect(find.textContaining('完全免费且开源'), findsWidgets);
    expect(find.textContaining('采用 GPL-3.0 许可'), findsWidgets);
    expect(find.textContaining('GPL-3.0'), findsWidgets);
    expect(find.textContaining('落雪查分器'), findsWidgets);
    expect(find.textContaining('玩家头像与歌曲别名数据来自落雪查分器'), findsOneWidget);
    expect(find.text('GitHub 仓库'), findsOneWidget);
    expect(find.text('https://github.com/illusionobj/Ichino'), findsOneWidget);
    expect(find.byTooltip('打开 GitHub 仓库'), findsOneWidget);
    expect(find.text('查看许可证要点'), findsOneWidget);

    await tester.tap(find.text('查看许可证要点'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('GPL-3.0 许可证要点'), findsOneWidget);
    expect(find.textContaining('完整文本以 LICENSE'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '关闭'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('GPL-3.0 许可证要点'), findsNothing);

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

    await tester.tap(find.text('更多').last);
    await settle(tester);
    final aboutItem = find.text('关于').last;
    await tester.ensureVisible(aboutItem);
    await tester.tap(aboutItem);
    await settle(tester);
    await settle(tester);

    expect(find.text('关于 Ichino'), findsOneWidget);
    expect(find.textContaining('落雪查分器'), findsWidgets);
    expect(find.textContaining('完全免费且开源'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
