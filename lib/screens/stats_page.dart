import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_config.dart';
import '../models/mapping.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/song_picker.dart';
import 'page_helpers.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  final TextEditingController _rating = TextEditingController();
  final TextEditingController _mileage = TextEditingController();
  final TextEditingController _customSongId = TextEditingController();
  SongInfo? _deleteSong;
  int _level = 3;

  static const List<String> _levelLabels = <String>[
    'Basic 0',
    'Advanced 1',
    'Expert 2',
    'Master 3',
    'Re:Master 4',
  ];

  AppController get controller => widget.controller;

  @override
  void dispose() {
    _rating.dispose();
    _mileage.dispose();
    _customSongId.dispose();
    super.dispose();
  }

  int? get _deleteSongId {
    final custom = _customSongId.text.trim();
    if (custom.isNotEmpty) return int.tryParse(custom);
    return _deleteSong?.id;
  }

  Map<String, dynamic>? _findScore(int? songId) {
    if (songId == null) return null;
    final snapshot = controller.snapshot;
    if (snapshot == null) return null;
    for (final detail in snapshot.musicList) {
      final musicId = (detail['musicId'] as num?)?.toInt();
      final level = (detail['level'] as num?)?.toInt();
      if (musicId == songId && level == _level) return detail;
    }
    return null;
  }

  String _difficultyName(int level) {
    if (level >= 0 && level < _levelLabels.length) {
      return _levelLabels[level].split(' ').first;
    }
    return 'Difficulty $level';
  }

  Future<void> _applyRating() async {
    final raw = _rating.text.trim();
    if (raw.isEmpty) {
      await showErrorSnack(context, 'Enter a rating', controller);
      return;
    }
    final value = int.tryParse(raw);
    if (value == null || value < 0 || value > 99999) {
      await showErrorSnack(context, 'Rating must be an integer between 0 and 99,999', controller);
      return;
    }
    await runWrite(
      context,
      controller.setRating(playerRating: value, previewRating: value),
    );
  }

  Future<void> _applyMileage() async {
    final raw = _mileage.text.trim();
    final value = int.tryParse(raw);
    if (value == null) {
      await showErrorSnack(context, 'mai-Miles must be a whole number', controller);
      return;
    }
    if (value < IchinoDefaults.int32Min || value > IchinoDefaults.int32Max) {
      await showErrorSnack(
        context,
        'mai-Miles must be between ${IchinoDefaults.int32Min} and ${IchinoDefaults.int32Max}',
        controller,
      );
      return;
    }
    await runWrite(context, controller.setMileage(value));
  }

  Future<void> _pickDeleteSong() async {
    final mapping = controller.mapping;
    if (mapping == null) {
      await showErrorSnack(context, 'Mapping is still loading. You can enter a custom song ID.', controller);
      return;
    }
    final picked = await showSongPicker(
      context,
      controller: controller,
      title: 'Choose a song to clear its score',
      multiple: false,
    );
    if (picked != null && picked.isNotEmpty && mounted) {
      final song = mapping.songById(picked.first);
      if (song != null) {
        setState(() {
          _deleteSong = song;
          _customSongId.clear();
        });
      }
    }
  }

  Future<void> _deleteScore() async {
    final songId = _deleteSongId;
    if (songId == null || songId <= 0) {
      await showErrorSnack(context, 'Choose a song or enter a custom song ID', controller);
      return;
    }
    final existing = _findScore(songId);
    if (existing == null) {
      await showErrorSnack(context, 'No score for this difficulty', controller);
      return;
    }
    final songName = controller.mapping?.songById(songId)?.name ?? '#$songId';
    final confirmed = await showIchinoConfirm(
      context,
      title: 'Delete the ${_difficultyName(_level)} score for “$songName”?',
      body: 'This deletes the score and clears its flags for this difficulty. This cannot be undone.',
      confirmLabel: 'Delete score',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await runWrite(context, controller.deleteScore(songId, _level));
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot;
    final songId = _deleteSongId;
    final existing = _findScore(songId);
    final custom = _customSongId.text.trim().isNotEmpty;
    final songLabel = _deleteSong != null && !custom
        ? '${_deleteSong!.name} · #${_deleteSong!.id}'
        : custom
        ? 'Custom song #${_customSongId.text.trim()}'
        : 'No song selected';
    final allowWrite =
        controller.writeBlockedReason() == null && !controller.busyWrite;
    final achievement = (existing?['achievement'] as num?)?.toInt() ?? 0;
    final achievementText = existing == null
        ? 'No record'
        : achievement == 0
        ? '0 (empty / pending deletion)'
        : '${(achievement / 10000).toStringAsFixed(4)}%';
    return PageFrame(
      children: <Widget>[
        SessionGateBanner(controller: controller),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 880;
            final rating = _buildRatingCard(context, snapshot, allowWrite);
            final mileage = _buildMileageCard(context, snapshot, allowWrite);
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[rating, const SizedBox(height: 18), mileage],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(flex: 6, child: rating),
                const SizedBox(width: 18),
                Expanded(flex: 5, child: mileage),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        _buildDeleteCard(
          context,
          snapshot: snapshot,
          allowWrite: allowWrite,
          songId: songId,
          songLabel: songLabel,
          achievementText: achievementText,
          existing: existing,
        ),
      ],
    );
  }

  Widget _buildRatingCard(
    BuildContext context,
    dynamic snapshot,
    bool allowWrite,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(icon: Icons.trending_up_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Edit rating', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            snapshot == null
                ? 'Sync account data to see your current rating.'
                : 'Player rating ${snapshot.playerRating} · Preview rating ${snapshot.previewRating}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _rating,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: InputDecoration(
              labelText: 'Rating',
              hintText: snapshot == null
                  ? 'e.g. 15000'
                  : 'Player ${snapshot.playerRating} / Preview ${snapshot.previewRating}',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: allowWrite ? _applyRating : null,
            icon: const IchinoIcon(Icons.bolt_rounded, size: 20),
            label: Text(controller.busyWrite ? 'Writing…' : 'Apply rating'),
          ),
        ],
      ),
    );
  }

  Widget _buildMileageCard(
    BuildContext context,
    dynamic snapshot,
    bool allowWrite,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final currentPoint = snapshot == null ? '—' : '${snapshot.point}';
    final currentTotal = snapshot == null ? '—' : '${snapshot.totalPoint}';
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(
                icon: Icons.explore_rounded,
                background: Color(0xFFDCE6FF),
                foreground: Color(0xFF0B2A8A),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Edit mai-Miles', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.secondaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Current mai-Miles', style: theme.textTheme.labelMedium),
                      const SizedBox(height: 4),
                      Text(currentPoint, style: theme.textTheme.headlineSmall),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Lifetime miles', style: theme.textTheme.labelMedium),
                      const SizedBox(height: 4),
                      Text(currentTotal, style: theme.textTheme.headlineSmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _mileage,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp(r'[0-9-]')),
            ],
            decoration: InputDecoration(
              labelText: 'mai-Miles',
              hintText: snapshot == null ? 'e.g. 99999' : 'Current: ${snapshot.point}',
              helperText:
                  'Range: ${IchinoDefaults.int32Min} to ${IchinoDefaults.int32Max}',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.secondary,
              foregroundColor: scheme.onSecondary,
            ),
            onPressed: allowWrite ? _applyMileage : null,
            icon: const IchinoIcon(Icons.explore_rounded, size: 20),
            label: Text(controller.busyWrite ? 'Writing…' : 'Set mai-Miles'),
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteCard(
    BuildContext context, {
    required dynamic snapshot,
    required bool allowWrite,
    required int? songId,
    required String songLabel,
    required String achievementText,
    required Map<String, dynamic>? existing,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasScore = existing != null;
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(
                icon: Icons.delete_sweep_rounded,
                background: Color(0xFFDCE3FF),
                foreground: Color(0xFF0B2A8A),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Delete song score', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
              PillTag(
                icon: Icons.warning_amber_rounded,
                label: 'Permanent',
                foreground: scheme.onErrorContainer,
                background: scheme.errorContainer,
              ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              final picker = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Songs', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh.withValues(
                              alpha: 0.6,
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: <Widget>[
                              IchinoIcon(
                                Icons.music_note_rounded,
                                size: 20,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  songLabel,
                                  style: theme.textTheme.bodyMedium,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: _pickDeleteSong,
                        icon: const IchinoIcon(
                          Icons.travel_explore_rounded,
                          size: 18,
                        ),
                        label: const Text('Choose song'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _customSongId,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    onChanged: (value) {
                      setState(() {
                        if (value.trim().isNotEmpty) _deleteSong = null;
                      });
                    },
                    decoration: const InputDecoration(
                      labelText: 'Custom song ID',
                      helperText: 'Overrides the selection above',
                    ),
                  ),
                ],
              );
              final levelPicker = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Difficulty', style: theme.textTheme.labelMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List<Widget>.generate(_levelLabels.length, (
                      index,
                    ) {
                      return ChoiceChip(
                        selected: _level == index,
                        label: Text(_levelLabels[index]),
                        onSelected: (_) => setState(() => _level = index),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: hasScore
                          ? scheme.errorContainer.withValues(alpha: 0.55)
                          : scheme.surfaceContainerHigh.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            IchinoIcon(
                              hasScore
                                  ? Icons.warning_amber_rounded
                                  : Icons.inbox_rounded,
                              size: 20,
                              color: hasScore ? scheme.error : scheme.outline,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                hasScore
                                    ? 'Current score: $achievementText'
                                    : (snapshot == null
                                          ? 'Sync account data first'
                                          : 'No score for this difficulty'),
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                          ],
                        ),
                        if (hasScore) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            'Submitting clears the score for this difficulty and records a score of 0.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    picker,
                    const SizedBox(height: 16),
                    levelPicker,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: picker),
                  const SizedBox(width: 20),
                  Expanded(child: levelPicker),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: allowWrite && hasScore ? _deleteScore : null,
              icon: const IchinoIcon(Icons.delete_forever_rounded, size: 20),
              label: Text(controller.busyWrite ? 'Writing…' : 'Delete score'),
            ),
          ),
        ],
      ),
    );
  }
}
