class CollectionItem {
  const CollectionItem({
    required this.id,
    required this.name,
    required this.genre,
    required this.kind,
  });

  final int id;
  final String name;
  final String genre;
  final int kind;
}

class PartnerInfo {
  const PartnerInfo({
    required this.id,
    required this.name,
    required this.genre,
  });

  final int id;
  final String name;
  final String genre;
}

class TicketInfo {
  const TicketInfo({
    required this.id,
    required this.name,
    required this.kindId,
    required this.kindName,
    required this.areaPercent,
    required this.maxCount,
    required this.detail,
  });

  final int id;
  final String name;
  final int kindId;
  final String kindName;
  final int areaPercent;
  final int maxCount;
  final String detail;

  bool get isPaid => kindName.toLowerCase() == 'paid';
  bool get isCollectionTicket => id != 0 && !isPaid;
}

class SongInfo {
  const SongInfo({
    required this.id,
    required this.name,
    required this.artist,
    required this.genre,
    required this.versionName,
    required this.lockType,
    required this.eventId,
    required this.disable,
  });

  final int id;
  final String name;
  final String artist;
  final String genre;
  final String versionName;
  final int lockType;
  final int eventId;
  final bool disable;

  bool get hasUnlockCondition => lockType != 0;
}

class CollectionTypeInfo {
  const CollectionTypeInfo({
    required this.id,
    required this.key,
    required this.genreName,
    required this.twoLine,
  });

  final int id;
  final String key;
  final String genreName;
  final String twoLine;
}

class A000Mapping {
  const A000Mapping({
    required this.source,
    required this.collectionTypes,
    required this.collections,
    required this.collectionLabels,
    required this.partners,
    required this.tickets,
    required this.songs,
  });

  final String source;
  final List<CollectionTypeInfo> collectionTypes;
  final Map<int, List<CollectionItem>> collections;
  final Map<int, String> collectionLabels;
  final List<PartnerInfo> partners;
  final List<TicketInfo> tickets;
  final List<SongInfo> songs;

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static String _str(Object? value) => value == null ? '' : value.toString();

  factory A000Mapping.fromJson(Map<String, dynamic> json) {
    final collections = <int, List<CollectionItem>>{};
    final labels = <int, String>{};
    final rawCollections = json['collections'];
    if (rawCollections is Map) {
      rawCollections.forEach((key, value) {
        if (value is! Map) return;
        final kind = _int(key);
        labels[kind] = _str(value['label']);
        final items = value['items'];
        if (items is! List) return;
        collections[kind] = items
            .whereType<Map>()
            .map(
              (entry) => CollectionItem(
                id: _int(entry['id']),
                name: _str(entry['name']),
                genre: _str(entry['genre']),
                kind: kind,
              ),
            )
            .toList();
      });
    }
    return A000Mapping(
      source: _str(json['source']),
      collectionTypes:
          (json['collectionTypes'] is List
                  ? json['collectionTypes'] as List
                  : const <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) => CollectionTypeInfo(
                  id: _int(entry['id']),
                  key: _str(entry['key']),
                  genreName: _str(entry['genreName']),
                  twoLine: _str(entry['twoLine']),
                ),
              )
              .toList(),
      collections: collections,
      collectionLabels: labels,
      partners:
          (json['partners'] is List
                  ? json['partners'] as List
                  : const <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) => PartnerInfo(
                  id: _int(entry['id']),
                  name: _str(entry['name']),
                  genre: _str(entry['genre']),
                ),
              )
              .toList(),
      tickets:
          (json['tickets'] is List
                  ? json['tickets'] as List
                  : const <dynamic>[])
              .whereType<Map>()
              .map(
                (entry) => TicketInfo(
                  id: _int(entry['id']),
                  name: _str(entry['name']),
                  kindId: _int(entry['ticketKind']),
                  kindName: _str(entry['kindName']),
                  areaPercent: _int(entry['areaPercent']),
                  maxCount: _int(entry['maxCount']),
                  detail: _str(entry['detail']),
                ),
              )
              .toList(),
      songs: (json['songs'] is List ? json['songs'] as List : const <dynamic>[])
          .whereType<Map>()
          .map(
            (entry) => SongInfo(
              id: _int(entry['id']),
              name: _str(entry['name']),
              artist: _str(entry['artist']),
              genre: _str(entry['genre']),
              versionName: _str(entry['versionName']),
              lockType: _int(entry['lockType']),
              eventId: _int(entry['eventId']),
              disable: entry['disable'] == true,
            ),
          )
          .toList(),
    );
  }

  List<CollectionItem> collectionFor(int kind) =>
      collections[kind] ?? const <CollectionItem>[];

  List<TicketInfo> get paidTickets =>
      tickets.where((ticket) => ticket.isPaid).toList();

  List<TicketInfo> get collectionTickets =>
      tickets.where((ticket) => ticket.isCollectionTicket).toList();

  TicketInfo? ticketById(int id) {
    for (final ticket in tickets) {
      if (ticket.id == id) return ticket;
    }
    return null;
  }

  PartnerInfo? partnerById(int id) {
    for (final partner in partners) {
      if (partner.id == id) return partner;
    }
    return null;
  }

  SongInfo? songById(int id) {
    for (final song in songs) {
      if (song.id == id) return song;
    }
    return null;
  }
}
