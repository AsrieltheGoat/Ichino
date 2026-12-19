import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/widgets/keyboard_dismiss.dart';

void main() {
  testWidgets('tapping outside a TextField dismisses keyboard focus', (
    tester,
  ) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: KeyboardDismissOnTap(
          child: Scaffold(
            body: Column(
              children: <Widget>[
                TextField(focusNode: focusNode),
                const SizedBox(height: 40),
                const Text('other content'),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    await tester.tap(find.text('other content'));
    await tester.pump();
    expect(focusNode.hasFocus, isFalse);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    // Tapping inside the active TextField should keep its focus.
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets(
    'pressing Paste keeps the field focused until the tap completes',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => switch (call.method) {
          'Clipboard.hasStrings' => <String, bool>{'value': true},
          'Clipboard.getData' => <String, String>{'text': '12345'},
          _ => null,
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => KeyboardDismissOnTap(child: child!),
          home: const Scaffold(body: Center(child: TextField())),
        ),
      );

      await tester.longPress(find.byType(TextField));
      await tester.pumpAndSettle();
      final paste = await tester.startGesture(
        tester.getCenter(find.text('Paste')),
      );
      await tester.pump(const Duration(milliseconds: 80));
      await paste.up();
      await tester.pumpAndSettle();

      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.controller.text, '12345');
      expect(field.focusNode.hasFocus, isTrue);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
