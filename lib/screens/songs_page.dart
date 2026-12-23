import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/song_picker.dart';
import 'page_helpers.dart';

class SongsPage extends StatefulWidget {
  const SongsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<SongsPage> createState() => _SongsPageState();
}

class _SongsPageState extends State<SongsPage> {
  final TextEditingController _customId = TextEditingController();
  final Set<int> _selected = <int>{};
  bool _base = false;
  bool _master = true;
  bool _remaster = true;

  AppController get controller => widget.controller;

  @override
  void dispose() {
    _customId.dispose();
    super.dispose();
  }

  Future<void> _addCustomId() async {
    final parsed = int.tryParse(_customId.text.trim());
    if (parsed == null || parsed <= 0) {
      await showErrorSnack(context, 'Custom song ID must be a positive integer', controller);
      return;
    }
    setState(() {
      _selected.add(parsed);
      _customId.clear();
    });
  }

  Future<void> _unlock() async {
    if (_selected.isEmpty) {
      await showErrorSnack(context, 'Select at least one song', controller);
      return;
    }
    if (!_base && !_master && !_remaster) {
      await showErrorSnack(context, 'Enable at least one unlock type', controller);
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
                    Text('Unlock settings', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _modeTile(
            context,
            icon: Icons.lock_open_rounded,
            label: 'Base / hidden songs',
            value: _base,
            owned: ownedBase.length,
            onChanged: (value) => setState(() => _base = value),
          ),
          const SizedBox(height: 10),
          _modeTile(
            context,
            icon: Icons.workspace_premium_rounded,
            label: 'Master difficulty',
            value: _master,
            owned: ownedMaster.length,
            onChanged: (value) => setState(() => _master = value),
          ),
          const SizedBox(height: 10),
          _modeTile(
            context,
            icon: Icons.auto_awesome_rounded,
            label: 'Re:Master difficulty',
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
              labelText: 'Custom song ID',
              helperText: 'You can enter a song ID missing from the mapping',
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _customId.text.trim().isEmpty ? null : _addCustomId,
              icon: const IchinoIcon(Icons.add_rounded, size: 18),
              label: const Text('Add to selection'),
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
                  'Selected: ${_selected.length}',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  _selected.isEmpty
                      ? 'Choose songs from the library or enter a custom ID above.'
                      : _selected.take(6).map((id) => _songName(id)).join(', ') +
                            (_selected.length > 6 ? ' and more' : ''),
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
              icon: const IchinoIcon(Icons.lock_open_rounded, size: 20),
              label: Text(controller.busyWrite ? 'Writing…' : 'Unlock selected songs'),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Unlocks songs without changing scores.',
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
          IchinoIcon(icon, size: 22, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: theme.textTheme.titleSmall),
                if (owned > 0) ...<Widget>[
                  const SizedBox(height: 2),
                  Text('Already owned: $owned', style: theme.textTheme.labelSmall),
                ],
              ],
            ),
          ),
          IchinoSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildLibrary(BuildContext context) {
    final theme = Theme.of(context);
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
                    Text('Song library', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SongPickerPanel(
            controller: controller,
            selected: _selected,
            onSelectedChanged: (next) => setState(() {
              _selected
                ..clear()
                ..addAll(next);
            }),
          ),
        ],
      ),
    );
  }
}
