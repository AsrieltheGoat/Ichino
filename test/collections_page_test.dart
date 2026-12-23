import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/account_snapshot.dart';
import 'package:ichino/screens/collections_page.dart';
import 'package:ichino/services/mapping_repository.dart';
import 'package:ichino/state/app_controller.dart';
import 'package:ichino/widgets/keyboard_dismiss.dart';

class _CountingSnapshot extends AccountSnapshot {
  _CountingSnapshot(List<Map<String, int>> items)
    : super(
        userAll: <String, dynamic>{'userItemList': items},
        warnings: const <String>[],
        refreshedAt: DateTime(2026),
      );

  int reads = 0;

  @override
  List<Map<String, dynamic>> get itemList {
    reads++;
    return super.itemList;
  }
}

class _CollectionsController extends AppController {
  _CollectionsController(this.snapshot, {required super.mappingOverride});

  @override
  final _CountingSnapshot snapshot;
}

void main() {
  testWidgets('title picker scans inventory once and shows unowned titles', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final mapping = (await tester.runAsync(MappingRepository().loadBundled))!;
    final titles = mapping.collectionFor(2);
    final owned = titles.first;
    final available = titles[1];
    final snapshot = _CountingSnapshot([
      {'itemKind': 2, 'itemId': owned.id, 'stock': 1},
      {'itemKind': 2, 'itemId': available.id, 'stock': 0},
      for (final title in titles)
        {'itemKind': 3, 'itemId': title.id, 'stock': 1},
    ]);
    final controller = _CollectionsController(
      snapshot,
      mappingOverride: mapping,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => KeyboardDismissOnTap(child: child!),
        home: Scaffold(body: CollectionsPage(controller: controller)),
      ),
    );

    final open = find.text('Browse mapping: Title');
    await tester.ensureVisible(open);
    snapshot.reads = 0;
    await tester.tap(open);
    expect(snapshot.reads, 1);
    await tester.pumpAndSettle();
    expect(find.text('Results: ${titles.length - 1}'), findsOneWidget);
    expect(find.text('#${owned.id}'), findsNothing);
    final search = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(search, 'ID #${available.id} ·');
    await tester.pumpAndSettle();
    expect(find.text('Results: 1'), findsOneWidget);
    await tester.tap(find.text('#${available.id}'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('#${available.id}'), findsOneWidget);

    await tester.ensureVisible(open);
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.text('Results: ${titles.length - 1}'), findsOneWidget);
    await tester.enterText(search, 'ID #${owned.id} ·');
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Results: ${titles.length - 1}'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });
}
