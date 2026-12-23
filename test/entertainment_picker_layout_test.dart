import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/main.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 650));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('entertainment song picker fits at 1360x880', (tester) async {
    tester.view.physicalSize = const Size(1360, 880);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final app = AppController();
    await tester.runAsync(app.init);
    await tester.pumpWidget(IchinoApp(controller: app));
    await _settle(tester);

    await tester.tap(find.text('Extras').first);
    await _settle(tester);
    await tester.tap(find.textContaining('Choose songs').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('New in Circle'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
  });
}
