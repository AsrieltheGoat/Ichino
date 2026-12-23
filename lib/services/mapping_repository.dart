import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../models/mapping.dart';

class MappingRepository {
  MappingRepository({this.documentsDirectory});

  static const String assetPath = 'assets/data/a000_mapping.json';
  static const String overlayFileName = 'ichino_mapping.json';

  final Future<Directory> Function()? documentsDirectory;

  Future<A000Mapping> loadBundled() async {
    final text = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      throw const FormatException('Invalid mapping format');
    }
    return A000Mapping.fromJson(decoded.cast<String, dynamic>());
  }

  /// Load the bundled mapping and merge saved entries imported from OPT files.
  Future<A000Mapping> loadActive() async {
    final bundled = await loadBundled();
    final overlay = await _readOverlay();
    return overlay == null ? bundled : bundled.merge(overlay);
  }

  /// Merge OPT entries into the local delta file, leaving bundled assets intact.
  Future<A000Mapping> importMapping(A000Mapping incoming) async {
    final overlay = await _readOverlay() ?? A000Mapping.empty();
    final next = overlay.merge(incoming);
    final directory =
        await (documentsDirectory?.call() ??
            getApplicationDocumentsDirectory());
    await directory.create(recursive: true);
    final file = File(
      '${directory.path}${Platform.pathSeparator}$overlayFileName',
    );
    await file.writeAsString(jsonEncode(next.toJson()), flush: true);
    return next;
  }

  Future<A000Mapping?> _readOverlay() async {
    try {
      final directory =
          await (documentsDirectory?.call() ??
              getApplicationDocumentsDirectory());
      final file = File(
        '${directory.path}${Platform.pathSeparator}$overlayFileName',
      );
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      return A000Mapping.fromJson(decoded.cast<String, dynamic>());
    } on Object {
      return null;
    }
  }
}
