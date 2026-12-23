import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/ichino_theme.dart';

/// Shared pages keep the original IconData. Only the glyph changes with the theme.
class IchinoIcon extends StatelessWidget {
  const IchinoIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.filled = false,
  });

  final IconData icon;
  final double? size;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    if (!IchinoUiStyleScope.isGoogleEra(context)) {
      return Icon(icon, size: size, color: color);
    }
    return Icon(
      _eraSymbols[icon] ?? icon,
      size: size,
      color: color,
      fill: filled ? 1 : 0,
      weight: filled ? 500 : 400,
      opticalSize: (size ?? 24.0).clamp(20.0, 48.0),
    );
  }
}

// Direct constant references let release builds remove unused glyphs.
final _eraSymbols = <IconData, IconData>{
  Icons.account_circle_rounded: Symbols.account_circle_rounded,
  Icons.account_tree_rounded: Symbols.account_tree_rounded,
  Icons.add_card_rounded: Symbols.add_card_rounded,
  Icons.add_circle_outline_rounded: Symbols.add_circle_rounded,
  Icons.add_rounded: Symbols.add_rounded,
  Icons.article_rounded: Symbols.article_rounded,
  Icons.auto_awesome_mosaic_rounded: Symbols.auto_awesome_mosaic_rounded,
  Icons.auto_awesome_rounded: Symbols.auto_awesome_rounded,
  Icons.badge_outlined: Symbols.badge_rounded,
  Icons.badge_rounded: Symbols.badge_rounded,
  Icons.balance_rounded: Symbols.balance_rounded,
  Icons.bolt_rounded: Symbols.bolt_rounded,
  Icons.brightness_auto_rounded: Symbols.brightness_auto_rounded,
  Icons.card_giftcard_outlined: Symbols.card_giftcard_rounded,
  Icons.card_giftcard_rounded: Symbols.card_giftcard_rounded,
  Icons.card_membership_rounded: Symbols.card_membership_rounded,
  Icons.check_circle_rounded: Symbols.check_circle_rounded,
  Icons.check_rounded: Symbols.check_rounded,
  Icons.circle: Symbols.circle_rounded,
  Icons.clear_rounded: Symbols.clear_rounded,
  Icons.close_rounded: Symbols.close_rounded,
  Icons.cloud_download_rounded: Symbols.cloud_download_rounded,
  Icons.cloud_outlined: Symbols.cloud_rounded,
  Icons.code_rounded: Symbols.code_rounded,
  Icons.colorize_rounded: Symbols.colorize_rounded,
  Icons.commit_rounded: Symbols.commit_rounded,
  Icons.confirmation_number_outlined: Symbols.confirmation_number_rounded,
  Icons.confirmation_number_rounded: Symbols.confirmation_number_rounded,
  Icons.content_paste_go_rounded: Symbols.content_paste_go_rounded,
  Icons.copy_rounded: Symbols.content_copy_rounded,
  Icons.dark_mode_rounded: Symbols.dark_mode_rounded,
  Icons.delete_forever_rounded: Symbols.delete_forever_rounded,
  Icons.delete_sweep_outlined: Symbols.delete_sweep_rounded,
  Icons.delete_sweep_rounded: Symbols.delete_sweep_rounded,
  Icons.drive_file_move_rounded: Symbols.drive_file_move_rounded,
  Icons.error_outline_rounded: Symbols.error_rounded,
  Icons.error_rounded: Symbols.error_rounded,
  Icons.explore_rounded: Symbols.explore_rounded,
  Icons.favorite_rounded: Symbols.favorite_rounded,
  Icons.flutter_dash: Symbols.flutter_dash_rounded,
  Icons.folder_open_rounded: Symbols.folder_open_rounded,
  Icons.gpp_bad_rounded: Symbols.gpp_bad_rounded,
  Icons.grid_view_rounded: Symbols.grid_view_rounded,
  Icons.group_add_rounded: Symbols.group_add_rounded,
  Icons.groups_rounded: Symbols.groups_rounded,
  Icons.help_outline_rounded: Symbols.help_rounded,
  Icons.history_rounded: Symbols.history_rounded,
  Icons.home_outlined: Symbols.home_rounded,
  Icons.home_rounded: Symbols.home_rounded,
  Icons.hourglass_top_rounded: Symbols.hourglass_top_rounded,
  Icons.hub_rounded: Symbols.hub_rounded,
  Icons.inbox_rounded: Symbols.inbox_rounded,
  Icons.info_outline_rounded: Symbols.info_rounded,
  Icons.info_rounded: Symbols.info_rounded,
  Icons.inventory_2_rounded: Symbols.inventory_2_rounded,
  Icons.library_music_outlined: Symbols.library_music_rounded,
  Icons.library_music_rounded: Symbols.library_music_rounded,
  Icons.light_mode_rounded: Symbols.light_mode_rounded,
  Icons.link_rounded: Symbols.link_rounded,
  Icons.location_on_outlined: Symbols.location_on_rounded,
  Icons.lock_open_rounded: Symbols.lock_open_rounded,
  Icons.lock_outline_rounded: Symbols.lock_rounded,
  Icons.login_rounded: Symbols.login_rounded,
  Icons.logout_rounded: Symbols.logout_rounded,
  Icons.looks_one_rounded: Symbols.looks_one_rounded,
  Icons.music_note_rounded: Symbols.music_note_rounded,
  Icons.palette_rounded: Symbols.palette_rounded,
  Icons.person: Symbols.person_rounded,
  Icons.person_rounded: Symbols.person_rounded,
  Icons.priority_high_rounded: Symbols.priority_high_rounded,
  Icons.qr_code_scanner_rounded: Symbols.qr_code_scanner_rounded,
  Icons.queue_music_rounded: Symbols.queue_music_rounded,
  Icons.radio_button_checked_rounded: Symbols.radio_button_checked_rounded,
  Icons.radio_button_unchecked_rounded: Symbols.radio_button_unchecked_rounded,
  Icons.receipt_long_rounded: Symbols.receipt_long_rounded,
  Icons.remove_rounded: Symbols.remove_rounded,
  Icons.rocket_launch_rounded: Symbols.rocket_launch_rounded,
  Icons.search_off_rounded: Symbols.search_off_rounded,
  Icons.search_rounded: Symbols.search_rounded,
  Icons.sell_rounded: Symbols.sell_rounded,
  Icons.shield_rounded: Symbols.shield_rounded,
  Icons.sports_esports_rounded: Symbols.sports_esports_rounded,
  Icons.swap_horiz_rounded: Symbols.swap_horiz_rounded,
  Icons.sync_rounded: Symbols.sync_rounded,
  Icons.task_alt_rounded: Symbols.task_alt_rounded,
  Icons.timer_outlined: Symbols.timer_rounded,
  Icons.touch_app_rounded: Symbols.touch_app_rounded,
  Icons.travel_explore_rounded: Symbols.travel_explore_rounded,
  Icons.trending_up_rounded: Symbols.trending_up_rounded,
  Icons.tune_rounded: Symbols.tune_rounded,
  Icons.update_rounded: Symbols.update_rounded,
  Icons.upload_rounded: Symbols.upload_rounded,
  Icons.verified_rounded: Symbols.verified_rounded,
  Icons.verified_user_rounded: Symbols.verified_user_rounded,
  Icons.visibility_off_rounded: Symbols.visibility_off_rounded,
  Icons.visibility_rounded: Symbols.visibility_rounded,
  Icons.volunteer_activism_rounded: Symbols.volunteer_activism_rounded,
  Icons.warning_amber_rounded: Symbols.warning_rounded,
  Icons.widgets_rounded: Symbols.widgets_rounded,
  Icons.workspace_premium_rounded: Symbols.workspace_premium_rounded,
};
