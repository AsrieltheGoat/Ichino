import 'package:flutter/material.dart';

class IchinoNav {
  static const int dashboard = 0;
  static const int collections = 1;
  static const int tickets = 2;
  static const int partners = 3;
  static const int songs = 4;
  static const int stats = 5;
  static const int dataQuery = 6;
  static const int entertainment = 7;
  static const int opt = 8;
  static const int settings = 9;
  static const int about = 10;

  static const List<String> labels = <String>[
    'Overview',
    'Collectibles',
    'Tickets',
    'Travel Partners',
    'Unlock Songs',
    'Rating & Scores',
    'Song Search',
    'Extras',
    'OPT Workshop',
    'Settings',
    'About',
  ];

  static const List<IconData> icons = <IconData>[
    Icons.home_rounded,
    Icons.card_giftcard_rounded,
    Icons.confirmation_number_rounded,
    Icons.explore_rounded,
    Icons.library_music_rounded,
    Icons.trending_up_rounded,
    Icons.search_rounded,
    Icons.celebration_rounded,
    Icons.inventory_2_rounded,
    Icons.tune_rounded,
    Icons.info_rounded,
  ];
}
