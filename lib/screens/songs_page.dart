import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/mapping.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import 'page_helpers.dart';

class SongsPage extends StatefulWidget {
  const SongsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<SongsPage> createState() => _SongsPageState();
}

class _SongsPageState extends State<SongsPage> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _customId = TextEditingController();
  final Set<int> _selected = <int>{};
  String _filter = 'all';
  bool _base = false;
  bool _master = true;
  bool _remaster = true;

  AppController get controller => widget.controller;

  @override
  void dispose() {
    _search.dispose();
    _customId.dispose();
    super.dispose();
  }

  List<SongInfo> _visibleSongs() {
    final mapping = controller.mapping;
    if (mapping == null) return <SongInfo>[];
    final query = _search.text.trim().toLowerCase();
    return mapping.songs.where((song) {
      if (_filter == 'hidden' && song.lockType == 0) return false;
      if (_filter == 'selected' && !_selected.contains(song.id)) return false;
      if (query.isEmpty) return true;
      final aliases = controller.songAliases[song.id]?.join(' ') ?? '';
      return '${song.id} ${song.name} ${song.artist} ${song.genre} ${song.versionName} $aliases'
          .toLowerCase()
          .contains(query);
    }).toList();
  }

  void _toggle(int id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  Future<void> _addCustomId() async {
    final parsed = int.tryParse(_customId.text.trim());
    if (parsed == null || parsed <= 0) {
      await showErrorSnack(context, '自定义歌曲 ID 需为正整数', controller);
      return;
    }
    setState(() {
      _selected.add(parsed);
      _customId.clear();
    });
  }

  Future<void> _unlock() async {
    if (_selected.isEmpty) {
      await showErrorSnack(context, '请先选择至少一首歌曲', controller);
      return;
    }
    if (!_base && !_master && !_remaster) {
      await showErrorSnack(context, '请至少开启一种解锁类型', controller);
      return;
    }
    await runWrite(
      context,
      controller.unlockSongs(
        _selected,
        base: _base,
        master: _master,
        remaster: _remaster,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canIssue =
        controller.writeBlockedReason() == null && !controller.busyWrite;
    return PageFrame(
      children: <Widget>[
        SessionGateBanner(controller: controller),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final controls = _buildControls(context, canIssue);
            final library = _buildLibrary(context);
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  controls,
                  const SizedBox(height: 18),
                  library,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(width: 350, child: controls),
                const SizedBox(width: 18),
                Expanded(child: library),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildControls(BuildContext context, bool canIssue) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final snapshot = controller.snapshot;
    final ownedBase =
        snapshot
            ?.itemsOfKind(5)
            .map((e) => (e['itemId'] as num?)?.toInt())
            .whereType<int>()
            .toSet() ??
        <int>{};
    final ownedMaster =
        snapshot
            ?.itemsOfKind(6)
            .map((e) => (e['itemId'] as num?)?.toInt())
            .whereType<int>()
            .toSet() ??
        <int>{};
    final ownedRemaster =
        snapshot
            ?.itemsOfKind(7)
            .map((e) => (e['itemId'] as num?)?.toInt())
            .whereType<int>()
            .toSet() ??
        <int>{};

    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(
                icon: Icons.library_music_rounded,
                background: Color(0xFFDCE6FF),
                foreground: Color(0xFF0B2A8A),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('解锁设置', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      '三种物品类型，分别写入 userItemList',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _modeTile(
            context,
            icon: Icons.lock_open_rounded,
            label: '本体 / 隐藏曲解锁',
            code: 'itemKind 5',
            description: '解锁歌曲本体与隐藏曲，写入 ItemKind.Music',
            value: _base,
            owned: ownedBase.length,
            onChanged: (value) => setState(() => _base = value),
          ),
          const SizedBox(height: 10),
          _modeTile(
            context,
            icon: Icons.workspace_premium_rounded,
            label: 'Master 难度',
            code: 'itemKind 6',
            description: '写入 ItemKind.MusicMas',
            value: _master,
            owned: ownedMaster.length,
            onChanged: (value) => setState(() => _master = value),
          ),
          const SizedBox(height: 10),
          _modeTile(
            context,
            icon: Icons.auto_awesome_rounded,
            label: 'Re:Master 难度',
            code: 'itemKind 7',
            description: '写入 ItemKind.MusicRem',
            value: _remaster,
            owned: ownedRemaster.length,
            onChanged: (value) => setState(() => _remaster = value),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _customId,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: '自定义歌曲 ID',
              helperText: '可添加 mapping 之外或榜单暂未收录的歌曲 ID',
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _customId.text.trim().isEmpty ? null : _addCustomId,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('加入已选'),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '已选 ${_selected.length} 首',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  _selected.isEmpty
                      ? '在右侧歌曲库勾选歌曲，或在上方添加自定义 ID。'
                      : _selected.take(6).map((id) => _songName(id)).join('、') +
                            (_selected.length > 6 ? ' 等' : ''),
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canIssue && _selected.isNotEmpty ? _unlock : null,
              icon: const Icon(Icons.lock_open_rounded, size: 20),
              label: Text(controller.busyWrite ? '写入中…' : '解锁所选歌曲'),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '解锁只写入 itemKind 5 / 6 / 7 的 userItemList；歌曲成绩不在此页修改。',
            style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }

  String _songName(int id) {
    final song = controller.mapping?.songById(id);
    return song == null ? '#$id' : '${song.name} (#$id)';
  }

  Widget _modeTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String code,
    required String description,
    required bool value,
    required int owned,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: value
            ? scheme.primaryContainer.withValues(alpha: 0.45)
            : scheme.surfaceContainerHigh.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: value
              ? scheme.primary.withValues(alpha: 0.7)
              : Colors.transparent,
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 22, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('$label · $code', style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(description, style: theme.textTheme.bodySmall),
                if (owned > 0) ...<Widget>[
                  const SizedBox(height: 2),
                  Text('账号已持有 $owned 条', style: theme.textTheme.labelSmall),
                ],
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildLibrary(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mapping = controller.mapping;
    final filtered = _visibleSongs();
    final filters = <(String, String)>[
      ('all', '全部 ${mapping?.songs.length ?? 0}'),
      (
        'hidden',
        '隐藏 / 条件曲 ${mapping?.songs.where((s) => s.lockType != 0).length ?? 0}',
      ),
      ('selected', '已选 ${_selected.length}'),
    ];
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(
                icon: Icons.queue_music_rounded,
                background: Color(0xFFDCE6FF),
                foreground: Color(0xFF0B2A8A),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('歌曲库', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'id / 曲名 / 艺术家 / 分类 / 版本 / lockType',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: '搜索曲名、别名、ID、艺术家、分类、版本…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: '清空搜索',
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.clear_rounded),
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
                  '${filtered.length} 首匹配 · 已选 ${_selected.length} 首',
                  style: theme.textTheme.labelMedium,
                ),
              ),
              TextButton(
                onPressed: filtered.isEmpty
                    ? null
                    : () => setState(
                        () => _selected.addAll(filtered.map((s) => s.id)),
                      ),
                child: const Text('勾选当前筛选'),
              ),
              TextButton(
                onPressed: _selected.isEmpty
                    ? null
                    : () => setState(_selected.clear),
                child: const Text('清空已选'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            height: 560,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(20),
            ),
            clipBehavior: Clip.antiAlias,
            child: mapping == null
                ? Center(
                    child: Text(
                      'mapping 加载中…',
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                : filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.search_off_rounded,
                          size: 36,
                          color: scheme.outline,
                        ),
                        const SizedBox(height: 8),
                        Text('没有匹配的歌曲', style: theme.textTheme.titleMedium),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(8),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      final song = filtered[index];
                      final selected = _selected.contains(song.id);
                      return Material(
                        color: selected
                            ? scheme.primaryContainer.withValues(alpha: 0.45)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _toggle(song.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 7,
                            ),
                            child: Row(
                              children: <Widget>[
                                Checkbox(
                                  value: selected,
                                  onChanged: (_) => _toggle(song.id),
                                  visualDensity: VisualDensity.compact,
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  constraints: const BoxConstraints(
                                    minWidth: 52,
                                  ),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                    label: '条件曲',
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
      ),
    );
  }
}
