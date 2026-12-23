import 'dart:io';

import 'package:xml/xml.dart';

import '../models/mapping.dart';

/// Read client mapping XML from an extracted OPT directory.
///
/// The client reads the following data from the mounted directory: `music`, `partner`, `title`, `icon`,
/// `plate`, `frame`, `ticket` and `collectionType`.
class OptMappingExtractor {
  static const List<(String, int, String)> _collectionFolders =
      <(String, int, String)>[
        ('title', 2, 'Title'),
        ('icon', 3, 'Icon'),
        ('plate', 1, 'Nameplate'),
        ('frame', 11, 'Background'),
      ];

  static const Set<String> _dataFolders = <String>{
    'music',
    'partner',
    'title',
    'icon',
    'plate',
    'frame',
    'ticket',
    'collectionType',
  };

  static Future<A000Mapping> extract(Directory directory) async {
    final roots = await _findDataRoots(directory);
    if (roots.isEmpty) return A000Mapping.empty();
    var result = A000Mapping.empty();
    for (final root in roots) {
      result = result.merge(await _extractRoot(root));
    }
    return result;
  }

  static Future<List<Directory>> _findDataRoots(Directory directory) async {
    final roots = <Directory>[];
    Future<void> visit(Directory current, int depth) async {
      if (!await current.exists()) return;
      final entities = await current.list().toList();
      final dirs = entities.whereType<Directory>().toList();
      if (dirs.any((dir) => _dataFolders.contains(_baseName(dir.path)))) {
        roots.add(current);
        return;
      }
      if (depth >= 2) return;
      dirs.sort((a, b) => a.path.compareTo(b.path));
      for (final dir in dirs) {
        await visit(dir, depth + 1);
      }
    }

    await visit(directory, 0);
    return roots;
  }

  static String _baseName(String path) =>
      path.split(Platform.pathSeparator).where((part) => part.isNotEmpty).last;

  static Future<List<XmlElement>> _folderDocuments(
    Directory root,
    String folderName,
  ) async {
    final folder = Directory(
      '${root.path}${Platform.pathSeparator}$folderName',
    );
    if (!await folder.exists()) return const <XmlElement>[];
    final subdirs =
        (await folder.list().toList()).whereType<Directory>().toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    final nodes = <XmlElement>[];
    for (final subdir in subdirs) {
      final files =
          (await subdir.list().toList())
              .whereType<File>()
              .where((file) => file.path.toLowerCase().endsWith('.xml'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      if (files.isEmpty) continue;
      try {
        final text = await files.first.readAsString();
        nodes.add(XmlDocument.parse(text).rootElement);
      } on Object {
        // Skip malformed XML files and continue reading the rest.
      }
    }
    return nodes;
  }

  static XmlElement? _child(XmlElement parent, String name) {
    for (final child in parent.childElements) {
      if (child.name.local == name) return child;
    }
    return null;
  }

  static String _text(XmlElement parent, String name) =>
      (_child(parent, name)?.innerText ?? '').trim();

  static _XmlRef _ref(XmlElement parent, String name) {
    final node = _child(parent, name);
    if (node == null) return const _XmlRef(0, '');
    final idText = _text(node, 'id');
    return _XmlRef(int.tryParse(idText) ?? 0, _text(node, 'str'));
  }

  static Future<A000Mapping> _extractRoot(Directory root) async {
    final collections = <int, List<CollectionItem>>{};
    final labels = <int, String>{};
    for (final (folder, kind, label) in _collectionFolders) {
      final byId = <int, CollectionItem>{};
      for (final node in await _folderDocuments(root, folder)) {
        final name = _ref(node, 'name');
        if (name.id <= 0 || name.str.isEmpty) continue;
        byId[name.id] = CollectionItem(
          id: name.id,
          name: name.str,
          genre: _ref(node, 'genre').str,
          kind: kind,
        );
      }
      if (byId.isEmpty) continue;
      collections[kind] = byId.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      labels[kind] = label;
    }

    final partnerById = <int, PartnerInfo>{};
    for (final node in await _folderDocuments(root, 'partner')) {
      final name = _ref(node, 'name');
      if (name.id <= 0 || name.str.isEmpty) continue;
      partnerById[name.id] = PartnerInfo(
        id: name.id,
        name: name.str,
        genre: _ref(node, 'genre').str,
      );
    }

    final ticketById = <int, TicketInfo>{};
    for (final node in await _folderDocuments(root, 'ticket')) {
      final name = _ref(node, 'name');
      if (name.id <= 0 || name.str.isEmpty) continue;
      final ticketKind = _ref(node, 'ticketKind');
      final isMoney = _text(node, 'isMoney').toLowerCase() == 'true';
      final kindName = isMoney ? 'Paid' : ticketKind.str;
      ticketById[name.id] = TicketInfo(
        id: name.id,
        name: name.str,
        kindId: ticketKind.id,
        kindName: kindName,
        areaPercent: int.tryParse(_text(node, 'areaPercent')) ?? 0,
        maxCount: int.tryParse(_text(node, 'maxCount')) ?? 0,
        detail: _text(node, 'detail'),
      );
    }

    final songById = <int, SongInfo>{};
    for (final node in await _folderDocuments(root, 'music')) {
      final name = _ref(node, 'name');
      if (name.id <= 0 || name.str.isEmpty) continue;
      songById[name.id] = SongInfo(
        id: name.id,
        name: name.str,
        artist: _ref(node, 'artistName').str,
        genre: _ref(node, 'genreName').str,
        versionName: _ref(node, 'AddVersion').str,
        lockType: int.tryParse(_text(node, 'lockType')) ?? 0,
        eventId: _ref(node, 'eventName').id,
        disable: _text(node, 'disable').toLowerCase() == 'true',
      );
    }

    final typeById = <int, CollectionTypeInfo>{};
    for (final node in await _folderDocuments(root, 'collectionType')) {
      final name = _ref(node, 'name');
      if (name.str.isEmpty) continue;
      typeById[name.id] = CollectionTypeInfo(
        id: name.id,
        key: name.str,
        genreName: _text(node, 'genreName'),
        twoLine: _text(node, 'genreNameTwoLine'),
      );
    }

    return A000Mapping(
      source: 'OPT',
      collectionTypes: typeById.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id)),
      collections: collections,
      collectionLabels: labels,
      partners: partnerById.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id)),
      tickets: ticketById.values.toList()..sort((a, b) => a.id.compareTo(b.id)),
      songs: songById.values.toList()..sort((a, b) => a.id.compareTo(b.id)),
    );
  }
}

class _XmlRef {
  const _XmlRef(this.id, this.str);

  final int id;
  final String str;
}

/// Summarize item counts for dialogs and logs.
String describeOptMapping(A000Mapping mapping) {
  final parts = <String>[];
  if (mapping.songs.isNotEmpty) parts.add('Songs: ${mapping.songs.length}');
  if (mapping.partners.isNotEmpty) {
    parts.add('Travel partners: ${mapping.partners.length}');
  }
  if (mapping.tickets.isNotEmpty) parts.add('Tickets: ${mapping.tickets.length}');
  final kinds = mapping.collections.keys.toList()..sort();
  for (final kind in kinds) {
    final items = mapping.collections[kind] ?? const <CollectionItem>[];
    if (items.isEmpty) continue;
    final label = mapping.collectionLabels[kind] ?? 'Collectibles';
    parts.add('$label: ${items.length}');
  }
  if (mapping.collectionTypes.isNotEmpty) {
    parts.add('Collectible categories: ${mapping.collectionTypes.length}');
  }
  return parts.join(', ');
}
