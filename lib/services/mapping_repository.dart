import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/mapping.dart';

class MappingRepository {
  static const String assetPath = 'assets/data/a000_mapping.json';

  Future<A000Mapping> loadBundled() async {
    final text = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      throw const FormatException('A000 mapping format is invalid');
    }
    return A000Mapping.fromJson(decoded.cast<String, dynamic>());
  }
}
