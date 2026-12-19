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
    '总览',
    '收藏品',
    '票据',
    '旅行伙伴',
    '歌曲解锁',
    'Rating & 成绩',
    '数据查询',
    '娱乐功能',
    'OPT 工坊',
    '设置',
    '关于',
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
