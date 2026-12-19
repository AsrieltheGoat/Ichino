import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/song_picker.dart';

class EntertainmentPage extends StatefulWidget {
  const EntertainmentPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<EntertainmentPage> createState() => _EntertainmentPageState();
}

class _EntertainmentPageState extends State<EntertainmentPage> {
  final Set<int> _selected = <int>{};
  AppController get controller => widget.controller;

  Future<void> _pickSongs() async {
    final picked = await showSongPicker(
      context,
      controller: controller,
      title: '选择要发送礼物的歌曲',
      subtitle: '以 ItemKind 4（礼物）发送，游戏内到礼物盒领取。',
      initialSelected: _selected,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _selected
        ..clear()
        ..addAll(picked);
    });
  }

  Future<void> _send() async {
    if (_selected.isEmpty) {
      showIchinoSnack(context, '请先选择至少一首歌曲', error: true);
      return;
    }
    final result = await controller.sendGiftSongs(_selected.toList());
    if (!mounted) return;
    showIchinoSnack(context, result.message, error: !result.ok);
    if (result.ok) {
      setState(_selected.clear);
    }
  }

  String _songName(int id) {
    final song = controller.mapping?.songById(id);
    return song == null ? '#$id' : '${song.name} (#$id)';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canSend =
        controller.writeBlockedReason() == null && !controller.busyWrite;
    return PageFrame(
      children: <Widget>[
        SessionGateBanner(controller: controller),
        Text('娱乐功能', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        ExpressiveCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const IconBadge(
                    icon: Icons.celebration_rounded,
                    background: Color(0xFFDCE6FF),
                    foreground: Color(0xFF0B2A8A),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('发送礼物歌曲', style: theme.textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          '使用 ItemKind 4 发送歌曲礼物，游戏内到礼物盒领取。',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: controller.busyWrite ? null : _pickSongs,
                    icon: const IchinoIcon(
                      Icons.library_music_rounded,
                      size: 18,
                    ),
                    label: Text('选择歌曲（已选 ${_selected.length} 首）'),
                  ),
                  if (_selected.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(_selected.clear),
                      child: const Text('清空已选'),
                    ),
                ],
              ),
              if (_selected.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final id in _selected)
                      InputChip(
                        label: Text(_songName(id)),
                        onDeleted: () => setState(() => _selected.remove(id)),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: canSend && _selected.isNotEmpty ? _send : null,
                  icon: const IchinoIcon(Icons.send_rounded, size: 20),
                  label: Text(controller.busyWrite ? '写入中…' : '发送礼物歌曲'),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '会写入 ItemKind 4（Present）条目（itemId = 5,000,000 + 歌曲 ID），并同步写入 Music 基础解锁。',
                style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
