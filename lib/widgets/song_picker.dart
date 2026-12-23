import 'package:flutter/material.dart';

import '../models/mapping.dart';
import '../state/app_controller.dart';
import 'ichino_widgets.dart';

enum SongListFilter { all, hidden, currentVersion, selected }

class SongPickerMatcher {
  static const String currentVersionName = 'CiRCLE';

  static bool isCurrentVersionSong(SongInfo song) =>
      song.versionName.trim().toLowerCase() == currentVersionName.toLowerCase();

  static bool matchesQuery(
    SongInfo song,
    String query,
    Map<int, List<String>> aliases,
  ) {
    if (query.isEmpty) return true;
    final alias = aliases[song.id]?.join(' ') ?? '';
    return '${song.id} ${song.name} ${song.artist} ${song.genre} '
            '${song.versionName} $alias'
        .toLowerCase()
        .contains(query);
  }

  static List<SongInfo> filter({
    required List<SongInfo> songs,
    required String query,
    required SongListFilter filter,
    required Set<int> selected,
    required Map<int, List<String>> aliases,
  }) {
    return songs.where((song) {
      if (!matchesQuery(song, query, aliases)) return false;
      switch (filter) {
        case SongListFilter.all:
          return true;
        case SongListFilter.hidden:
          return song.lockType != 0;
        case SongListFilter.currentVersion:
          return isCurrentVersionSong(song);
        case SongListFilter.selected:
          return selected.contains(song.id);
      }
    }).toList();
  }
}

/// Shared song picker list.
class SongPickerPanel extends StatefulWidget {
  const SongPickerPanel({
    super.key,
    required this.controller,
    required this.selected,
    required this.onSelectedChanged,
    this.initialFilter = SongListFilter.all,
    this.showSelectedFilter = true,
    this.showBulkActions = true,
    this.height = 560,
    this.onPick,
  });

  final AppController controller;
  final Set<int> selected;
  final ValueChanged<Set<int>> onSelectedChanged;
  final SongListFilter initialFilter;
  final bool showSelectedFilter;
  final bool showBulkActions;
  final double height;
  final ValueChanged<SongInfo>? onPick;

  @override
  State<SongPickerPanel> createState() => _SongPickerPanelState();
}

class _SongPickerPanelState extends State<SongPickerPanel> {
  late SongListFilter _filter = widget.initialFilter;
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<SongInfo> _visibleSongs(List<SongInfo> songs) {
    final query = _search.text.trim().toLowerCase();
    return SongPickerMatcher.filter(
      songs: songs,
      query: query,
      filter: _filter,
      selected: widget.selected,
      aliases: widget.controller.songAliases,
    );
  }

  void _tapSong(SongInfo song) {
    if (widget.onPick != null) {
      widget.onPick!(song);
      return;
    }
    final next = Set<int>.from(widget.selected);
    if (!next.add(song.id)) next.remove(song.id);
    widget.onSelectedChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mapping = widget.controller.mapping;
    final songs = mapping?.songs ?? const <SongInfo>[];
    final filtered = _visibleSongs(songs);
    final currentVersionCount = songs
        .where(SongPickerMatcher.isCurrentVersionSong)
        .length;
    final filters = <(SongListFilter, String)>[
      (SongListFilter.all, 'All ${songs.length}'),
      (
        SongListFilter.hidden,
        'Hidden / conditional ${songs.where((s) => s.lockType != 0).length}',
      ),
      (SongListFilter.currentVersion, 'New in Circle $currentVersionCount'),
      if (widget.showSelectedFilter)
        (SongListFilter.selected, 'Selected ${widget.selected.length}'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search by title, alias, ID, artist, category or version…',
            prefixIcon: const IchinoIcon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _search.clear();
                      setState(() {});
                    },
                    icon: const IchinoIcon(Icons.clear_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: filters
              .map(
                (item) => ChoiceChip(
                  selected: _filter == item.$1,
                  label: Text(item.$2),
                  onSelected: (_) => setState(() => _filter = item.$1),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Matches: ${filtered.length} · Selected: ${widget.selected.length}',
                style: theme.textTheme.labelMedium,
              ),
            ),
            if (widget.showBulkActions) ...<Widget>[
              TextButton(
                onPressed: filtered.isEmpty
                    ? null
                    : () => widget.onSelectedChanged(<int>{
                        ...widget.selected,
                        ...filtered.map((song) => song.id),
                      }),
                child: const Text('Select all matches'),
              ),
              TextButton(
                onPressed: widget.selected.isEmpty
                    ? null
                    : () => widget.onSelectedChanged(<int>{}),
                child: const Text('Clear selection'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: mapping == null
              ? Center(
                  child: Text(
                    'Loading mapping…',
                    style: theme.textTheme.bodyMedium,
                  ),
                )
              : filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      IchinoIcon(
                        Icons.search_off_rounded,
                        size: 36,
                        color: scheme.outline,
                      ),
                      const SizedBox(height: 8),
                      Text('No matching songs', style: theme.textTheme.titleMedium),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(8),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final song = filtered[index];
                    final selected = widget.selected.contains(song.id);
                    return Material(
                      color: selected
                          ? scheme.primaryContainer.withValues(alpha: 0.45)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _tapSong(song),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 7,
                          ),
                          child: Row(
                            children: <Widget>[
                              Checkbox(
                                value: selected,
                                onChanged: (_) => _tapSong(song),
                                visualDensity: VisualDensity.compact,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 5,
                                ),
                                constraints: const BoxConstraints(minWidth: 52),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLowest,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${song.id}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      song.name,
                                      style: theme.textTheme.titleSmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${song.artist} · ${song.genre} · ${song.versionName}',
                                      style: theme.textTheme.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              if (song.lockType != 0)
                                PillTag(
                                  label: 'Conditional',
                                  foreground: scheme.onTertiaryContainer,
                                  background: scheme.tertiaryContainer,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

Future<List<int>?> showSongPicker(
  BuildContext context, {
  required AppController controller,
  required String title,
  String? subtitle,
  Set<int> initialSelected = const <int>{},
  bool multiple = true,
}) async {
  final selected = <int>{...initialSelected};
  return showModalBottomSheet<List<int>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.86,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                title,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              if (subtitle != null) ...<Widget>[
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: const IchinoIcon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final listHeight = (constraints.maxHeight - 300)
                              .clamp(120.0, 10000.0)
                              .toDouble();
                          return SongPickerPanel(
                            controller: controller,
                            selected: selected,
                            showSelectedFilter: multiple,
                            showBulkActions: multiple,
                            height: listHeight,
                            onSelectedChanged: (next) => setSheetState(() {
                              selected
                                ..clear()
                                ..addAll(next);
                            }),
                            onPick: multiple
                                ? null
                                : (song) =>
                                      Navigator.of(sheetContext)
                                          .pop(<int>[song.id]),
                          );
                        },
                      ),
                    ),
                    if (multiple) ...<Widget>[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: selected.isEmpty
                              ? null
                              : () =>
                                    Navigator.of(sheetContext)
                                        .pop(selected.toList()),
                          child: Text('Use selection (${selected.length})'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
