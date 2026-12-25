import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/query_song.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import 'best50_page.dart';

class DataQueryPage extends StatefulWidget {
  const DataQueryPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<DataQueryPage> createState() => _DataQueryPageState();
}

class _DataQueryPageState extends State<DataQueryPage> {
  final _search = TextEditingController();
  int? _selectedId;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.controller.songQueryService;
    return FutureBuilder<List<QuerySong>>(
      future: service.songs,
      builder: (context, songs) => FutureBuilder<ChartFits>(
        future: service.fits,
        builder: (context, fits) => _buildPage(context, songs, fits),
      ),
    );
  }

  Widget _buildPage(
    BuildContext context,
    AsyncSnapshot<List<QuerySong>> songs,
    AsyncSnapshot<ChartFits> fits,
  ) {
    final theme = Theme.of(context);
    final aliases = widget.controller.songAliases;
    final loadingAliases = widget.controller.busySongAliases;
    final loading =
        songs.connectionState == ConnectionState.waiting ||
        fits.connectionState == ConnectionState.waiting ||
        loadingAliases;
    final failed = [
      if (songs.hasError) 'Song list',
      if (!loadingAliases && aliases.isEmpty) 'Song aliases',
      if (fits.hasError) 'Fitted constant',
    ];
    void refresh() {
      final all = failed.isEmpty;
      setState(() {
        widget.controller.songQueryService.refresh(
          songs: all || songs.hasError,
          fits: all || fits.hasError,
        );
      });
      if (all || aliases.isEmpty) {
        unawaited(
          widget.controller.refreshSongAliases(force: true, silent: true),
        );
      }
    }

    final values = fits.data ?? const {};
    final matches = QuerySong.search(
      songs.data ?? const [],
      _search.text,
      aliases,
      values,
    );
    return PageFrame(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Song Search', style: theme.textTheme.headlineMedium),
            ),
            if (widget.controller.isLoggedIn)
              TextButton.icon(
                onPressed: () {
                  FocusScope.of(context).unfocus();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Best50Page(controller: widget.controller),
                    ),
                  );
                },
                icon: const IchinoIcon(
                  Icons.workspace_premium_rounded,
                  size: 18,
                ),
                label: const Text('B50'),
              ),
            TextButton.icon(
              onPressed: loading ? null : refresh,
              icon: const IchinoIcon(Icons.sync_rounded, size: 18),
              label: Text(failed.isEmpty ? 'Refresh' : 'Retry'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() => _selectedId = null),
          decoration: InputDecoration(
            hintText: 'Search by title, alias, ID or chart constant',
            prefixIcon: const IchinoIcon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const IchinoIcon(Icons.clear_rounded),
                    tooltip: 'Clear search',
                    onPressed: () {
                      _search.clear();
                      setState(() => _selectedId = null);
                    },
                  ),
          ),
        ),
        if (loading) const LinearProgressIndicator(),
        const SizedBox(height: 12),
        if (failed.isNotEmpty)
          Text(
            '${failed.join(', ')} failed to load',
            style: TextStyle(color: theme.colorScheme.error),
          ),
        if (songs.hasData) ...[
          Text(
            matches.isNotEmpty
                ? '${matches.length} songs'
                : loading
                ? 'Searching…'
                : 'No matching songs',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 10),
          if (matches.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 800;
                final song = matches.firstWhere(
                  (song) => song.id == _selectedId,
                  orElse: () => matches.first,
                );
                final list = _songList(matches, song.id, wide);
                final details = _SongDetails(
                  song: song,
                  aliases: aliases[song.id] ?? const [],
                  loadingAliases: loadingAliases,
                  fits: values,
                );
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: list),
                      const SizedBox(width: 16),
                      Expanded(flex: 3, child: details),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (matches.length > 1) ...[
                      list,
                      const SizedBox(height: 12),
                    ],
                    details,
                  ],
                );
              },
            ),
        ],
      ],
    );
  }

  Widget _songList(List<QuerySong> songs, int selected, bool wide) {
    final theme = Theme.of(context);
    final height = math.min(songs.length * 68.0, wide ? 544.0 : 204.0);
    return ExpressiveCard(
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        height: height,
        child: ListView.builder(
          key: ValueKey(_search.text),
          primary: false,
          itemCount: songs.length,
          itemBuilder: (context, index) {
            final song = songs[index];
            return Material(
              type: MaterialType.transparency,
              child: ListTile(
                minTileHeight: 68,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                selected: song.id == selected,
                selectedTileColor: theme.colorScheme.primaryContainer,
                selectedColor: theme.colorScheme.onPrimaryContainer,
                title: Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  '#${song.id}',
                  style: theme.textTheme.labelSmall,
                ),
                onTap: () {
                  FocusScope.of(context).unfocus();
                  setState(() => _selectedId = song.id);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SongDetails extends StatelessWidget {
  const _SongDetails({
    required this.song,
    required this.aliases,
    required this.loadingAliases,
    required this.fits,
  });

  final QuerySong song;
  final List<String> aliases;
  final bool loadingAliases;
  final ChartFits fits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metadata = [
      '#${song.id}',
      if (song.genre.isNotEmpty) song.genre,
      if (song.bpm != null) '${song.bpm} BPM',
    ];
    return ExpressiveCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 68,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.network(
                    'https://assets2.lxns.net/maimai/jacket/${song.id % 10000}.png',
                    cacheWidth: 180,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const IconBadge(
                      icon: Icons.music_note_rounded,
                      size: 68,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title, style: theme.textTheme.titleLarge),
                    Text(song.artist, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      metadata.join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('Song aliases', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          if (aliases.isNotEmpty)
            SelectableText(aliases.join(', '), style: theme.textTheme.bodyMedium)
          else
            Text(loadingAliases ? 'Loading…' : 'No aliases'),
          if (song.charts.isEmpty) const Text('No chart data'),
          for (final type
              in song.charts.map((chart) => chart.type).toSet()) ...[
            const Divider(height: 28),
            _chartTable(context, type),
          ],
          const SizedBox(height: 16),
          Text('Songs and aliases from LXNS. Fitted constants from Diving-Fish.', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _chartTable(BuildContext context, String type) {
    final theme = Theme.of(context);
    final name = switch (type) {
      'standard' => 'Standard',
      'dx' => 'DX',
      _ => 'Utage',
    };
    const labels = ['Basic', 'Advanced', 'Expert', 'Master', 'Re:Master'];
    final charts = song.charts.where((chart) => chart.type == type);
    return Table(
      columnWidths: const {0: FlexColumnWidth(1.6), 3: FlexColumnWidth(1.3)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            Text(name, style: theme.textTheme.titleSmall),
            for (final title in ['Level', 'Constant', 'Fitted constant'])
              Text(
                title,
                textAlign: TextAlign.end,
                style: theme.textTheme.labelMedium,
              ),
          ],
        ),
        for (final chart in charts)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  type == 'utage'
                      ? 'UTG'
                      : labels.elementAtOrNull(chart.difficulty) ?? '—',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              for (final value in [
                chart.level,
                chart.constant?.toStringAsFixed(1) ?? '—',
                chart.fittedConstant(fits)?.toStringAsFixed(2) ?? '—',
              ])
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
