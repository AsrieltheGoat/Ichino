import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_config.dart';
import '../models/mapping.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/pickers.dart';
import 'page_helpers.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  final TextEditingController _playerRating = TextEditingController();
  final TextEditingController _previewRating = TextEditingController();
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
    _playerRating.dispose();
    _previewRating.dispose();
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
    return '难度 $level';
  }

  Future<void> _applyRating() async {
    final pRaw = _playerRating.text.trim();
    final vRaw = _previewRating.text.trim();
    if (pRaw.isEmpty && vRaw.isEmpty) {
      await showErrorSnack(context, '请填写玩家 Rating 或预览 Rating', controller);
      return;
    }
    int? player;
    int? preview;
    if (pRaw.isNotEmpty) {
      player = int.tryParse(pRaw);
      if (player == null || player < 0 || player > 9999999) {
        await showErrorSnack(
          context,
          '玩家 Rating 需为 0 到 9,999,999 的整数',
          controller,
        );
        return;
      }
    }
    if (vRaw.isNotEmpty) {
      preview = int.tryParse(vRaw);
      if (preview == null || preview < 0 || preview > 9999999) {
        await showErrorSnack(
          context,
          '预览 Rating 需为 0 到 9,999,999 的整数',
          controller,
        );
        return;
      }
    }
    await runWrite(
      context,
      controller.setRating(playerRating: player, previewRating: preview),
    );
  }

  Future<void> _applyMileage() async {
    final raw = _mileage.text.trim();
    final value = int.tryParse(raw);
    if (value == null) {
      await showErrorSnack(context, '舞里程需为整数', controller);
      return;
    }
    if (value < IchinoDefaults.int32Min || value > IchinoDefaults.int32Max) {
      await showErrorSnack(
        context,
        '舞里程需在 ${IchinoDefaults.int32Min} 与 ${IchinoDefaults.int32Max} 之间',
        controller,
      );
      return;
    }
    await runWrite(context, controller.setMileage(value));
  }

  Future<void> _pickDeleteSong() async {
    final mapping = controller.mapping;
    if (mapping == null) {
      await showErrorSnack(context, 'mapping 尚未加载完成，可改用自定义歌曲 ID', controller);
      return;
    }
    final aliasesBySongId = controller.songAliases;
    final picked = await showSearchPicker<SongInfo>(
      context,
      title: '选择要删除成绩的歌曲',
      items: mapping.songs,
      labelOf: (song) => song.name,
      subtitleOf: (song) => '#${song.id} · ${song.artist} · ${song.genre}',
      searchTextOf: (song) {
        final aliases = aliasesBySongId[song.id]?.join(' ') ?? '';
        return '${song.id} ${song.name} ${song.artist} ${song.genre} ${song.versionName} $aliases';
      },
      badgeOf: (song) => '#${song.id}',
      hintText: '搜索曲名、别名、ID、艺术家…',
    );
    if (picked != null && mounted) {
      setState(() {
        _deleteSong = picked;
        _customSongId.clear();
      });
    }
  }

  Future<void> _deleteScore() async {
    final songId = _deleteSongId;
    if (songId == null || songId <= 0) {
      await showErrorSnack(context, '请先选择歌曲或填写自定义歌曲 ID', controller);
      return;
    }
    final existing = _findScore(songId);
    if (existing == null) {
      await showErrorSnack(context, '当前难度没有成绩记录', controller);
      return;
    }
    final songName = controller.mapping?.songById(songId)?.name ?? '#$songId';
    final confirmed = await showIchinoConfirm(
      context,
      title: '删除「$songName」${_difficultyName(_level)} 成绩？',
      body: '将删除该歌曲当前难度的成绩记录，并清空对应成绩标记。此操作不可撤销。',
      confirmLabel: '删除成绩',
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
        ? '自定义歌曲 #${_customSongId.text.trim()}'
        : '尚未选择歌曲';
    final allowWrite =
        controller.writeBlockedReason() == null && !controller.busyWrite;
    final achievement = (existing?['achievement'] as num?)?.toInt() ?? 0;
    final achievementText = existing == null
        ? '无记录'
        : achievement == 0
        ? '0（空成绩 / 待删除）'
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
                    Text('Rating 修改', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            snapshot == null
                ? '同步账号数据后可读取当前 Rating。'
                : '当前玩家 Rating ${snapshot.playerRating} · 预览 Rating ${snapshot.previewRating}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _playerRating,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: InputDecoration(
              labelText: '玩家 Rating',
              hintText: snapshot == null
                  ? '例如 15000'
                  : '当前 ${snapshot.playerRating}',
              helperText: '留空表示不改',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _previewRating,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: InputDecoration(
              labelText: '预览 Rating',
              hintText: snapshot == null
                  ? '例如 15000'
                  : '当前 ${snapshot.previewRating}',
              helperText: '留空表示不改',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: allowWrite ? _applyRating : null,
            icon: const IchinoIcon(Icons.bolt_rounded, size: 20),
            label: Text(controller.busyWrite ? '写入中…' : '应用 Rating 修改'),
          ),
          const SizedBox(height: 10),
          Text(
            '可只填一项；范围 0–9,999,999。',
            style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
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
                    Text('自定义舞里程', style: theme.textTheme.titleLarge),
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
                      Text('当前舞里程', style: theme.textTheme.labelMedium),
                      const SizedBox(height: 4),
                      Text(currentPoint, style: theme.textTheme.headlineSmall),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('累计里程', style: theme.textTheme.labelMedium),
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
              labelText: '舞里程',
              hintText: snapshot == null ? '例如 99999' : '当前 ${snapshot.point}',
              helperText:
                  '范围 ${IchinoDefaults.int32Min} 到 ${IchinoDefaults.int32Max}',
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
            label: Text(controller.busyWrite ? '写入中…' : '设置舞里程'),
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
                    Text('删除歌曲成绩', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
              PillTag(
                icon: Icons.warning_amber_rounded,
                label: '不可撤销',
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
                  Text('歌曲', style: theme.textTheme.labelMedium),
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
                        label: const Text('选歌'),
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
                      labelText: '自定义歌曲 ID',
                      helperText: '填写后优先使用此 ID',
                    ),
                  ),
                ],
              );
              final levelPicker = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('难度', style: theme.textTheme.labelMedium),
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
                                    ? '当前成绩：$achievementText'
                                    : (snapshot == null
                                          ? '请先同步账号数据'
                                          : '当前难度没有成绩记录'),
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                          ],
                        ),
                        if (hasScore) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            '发送后会清空该难度成绩，并记录一条 0 分成绩。',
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
              label: Text(controller.busyWrite ? '写入中…' : '删除成绩'),
            ),
          ),
        ],
      ),
    );
  }
}
