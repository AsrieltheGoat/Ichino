import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ichino/models/mapping.dart';

void main() {
  test('bundled A000 mapping has expected categories and tickets', () {
    final raw = File('assets/data/a000_mapping.json').readAsStringSync();
    final mapping = A000Mapping.fromJson(
      (jsonDecode(raw) as Map).cast<String, dynamic>(),
    );
    expect(mapping.songs.length, 1439);
    expect(mapping.partners.length, 27);
    expect(mapping.collectionFor(1).length, 462);
    expect(mapping.collectionFor(2).length, 3643);
    expect(mapping.collectionFor(3).length, 1289);
    expect(mapping.collectionFor(11).length, 439);
    expect(mapping.collectionLabels[2], '称号');
    expect(mapping.partnerById(12)?.name, 'ラズ');
    expect(mapping.songById(11911)?.name, 'Overdose');
    expect(mapping.songs.where((song) => song.lockType != 0).length, 33);

    expect(mapping.paidTickets.map((ticket) => ticket.id).toSet(), <int>{
      2,
      3,
      5,
    });
    final collectionIds = mapping.collectionTickets
        .map((ticket) => ticket.id)
        .toSet();
    expect(
      collectionIds.containsAll(<int>{11001, 30001, 30002, 30003}),
      isTrue,
    );
    expect(collectionIds.intersection(<int>{2, 3, 5}), isEmpty);
    expect(mapping.ticketById(5)?.areaPercent, 500);
    expect(mapping.ticketById(5)?.kindName, 'Paid');
  });
}
