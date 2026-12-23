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
      title: 'Choose songs to send as gifts',
      subtitle: 'Sent as ItemKind 4 (Present). Claim them in the in-game gift box.',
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
      showIchinoSnack(context, 'Select at least one song', error: true);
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
        Text('Extras', style: theme.textTheme.headlineMedium),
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
                        Text('Send song gifts', style: theme.textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          'Send songs as ItemKind 4 gifts. Claim them in the in-game gift box.',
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
                    label: Text('Choose songs (${_selected.length} selected)'),
                  ),
                  if (_selected.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(_selected.clear),
                      child: const Text('Clear selection'),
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
                  label: Text(controller.busyWrite ? 'Writing…' : 'Send song gifts'),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Adds ItemKind 4 (Present) entries to userItemList with itemId = 5,000,000 + song ID.',
                style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
