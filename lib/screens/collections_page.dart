import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/mapping.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/pickers.dart';
import 'page_helpers.dart';

class CollectionsPage extends StatefulWidget {
  const CollectionsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<CollectionsPage> createState() => _CollectionsPageState();
}

class _CollectionsPageState extends State<CollectionsPage> {
  static const List<int> _kinds = <int>[2, 3, 1, 11];
  final TextEditingController _quantity = TextEditingController(text: '1');
  final TextEditingController _customId = TextEditingController();
  int _kind = 2;
  CollectionItem? _selected;

  AppController get controller => widget.controller;

  @override
  void dispose() {
    _quantity.dispose();
    _customId.dispose();
    super.dispose();
  }

  String _kindLabel(int kind) {
    final label = controller.mapping?.collectionLabels[kind];
    if (label != null && label.isNotEmpty) return label;
    switch (kind) {
      case 2:
        return 'Title';
      case 3:
        return 'Icon';
      case 1:
        return 'Nameplate';
      case 11:
        return 'Background';
      default:
        return 'Collectibles';
    }
  }

  int _kindCount(int kind) =>
      controller.mapping?.collectionFor(kind).length ?? 0;

  int _ownedCount(int kind) =>
      controller.snapshot?.itemsOfKind(kind).length ?? 0;

  Future<void> _pickItem() async {
    final mapping = controller.mapping;
    if (mapping == null) {
      await showErrorSnack(context, 'Mapping is still loading', controller);
      return;
    }
    final ownedIds =
        controller.snapshot?.ownedItemIds(_kind).toSet() ?? const <int>{};
    final items = mapping
        .collectionFor(_kind)
        .where((item) => !ownedIds.contains(item.id))
        .toList();
    if (items.isEmpty) {
      await showErrorSnack(context, 'You already own every collectible in this category', controller);
      return;
    }
    final picked = await showSearchPicker<CollectionItem>(
      context,
      title: 'Select: ${_kindLabel(_kind)}',
      items: items,
      labelOf: (item) => item.name,
      subtitleOf: (item) =>
          'ID #${item.id} · Category: ${item.genre.isEmpty ? '—' : item.genre}',
      searchTextOf: (item) => '${item.id} ${item.name} ${item.genre}',
      badgeOf: (item) => '#${item.id}',
      hintText: 'Search by name, ID or category…',
    );
    if (picked != null && mounted) {
      setState(() {
        _selected = picked;
        _customId.clear();
      });
    }
  }

  Future<void> _send() async {
    final quantity = readQuantity(context, _quantity, controller);
    if (quantity == null) return;
    final custom = _customId.text.trim();
    final int itemId;
    if (custom.isNotEmpty) {
      final parsed = int.tryParse(custom);
      if (parsed == null || parsed <= 0) {
        await showErrorSnack(context, 'Custom ID must be a positive integer', controller);
        return;
      }
      itemId = parsed;
    } else if (_selected != null) {
      itemId = _selected!.id;
    } else {
      await showErrorSnack(
        context,
        'Select a collectible from the mapping or enter a custom ID',
        controller,
      );
      return;
    }
    await runWrite(
      context,
      controller.issueCollection(
        kind: _kind,
        itemId: itemId,
        quantity: quantity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allowIssue =
        controller.writeBlockedReason() == null && !controller.busyWrite;
    return PageFrame(
      children: <Widget>[
        SessionGateBanner(controller: controller),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 880;
            final editor = _buildEditor(context, allowIssue);
            final side = _buildSide(context);
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[editor, const SizedBox(height: 18), side],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(flex: 6, child: editor),
                const SizedBox(width: 18),
                Expanded(flex: 4, child: side),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildEditor(BuildContext context, bool canIssue) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = _selected;
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(icon: Icons.auto_awesome_mosaic_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Grant collectible', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Collectible category', style: theme.textTheme.labelMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _kinds.map((kind) {
              final selectedKind = _kind == kind;
              return ChoiceChip(
                selected: selectedKind,
                label: Text('${_kindLabel(kind)} · ${_kindCount(kind)}'),
                onSelected: (_) {
                  setState(() {
                    _kind = kind;
                    _selected = null;
                    _customId.clear();
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: selected == null
                  ? scheme.surfaceContainerHigh.withValues(alpha: 0.55)
                  : scheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: selected == null
                ? Row(
                    children: <Widget>[
                      IchinoIcon(
                        Icons.touch_app_rounded,
                        color: scheme.outline,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${_kindLabel(_kind)}: none selected',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '#${selected.id}',
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              selected.name,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_kindLabel(_kind)} · Category: ${selected.genre.isEmpty ? '—' : selected.genre}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _pickItem,
                icon: const IchinoIcon(Icons.travel_explore_rounded, size: 18),
                label: Text('Browse mapping: ${_kindLabel(_kind)}'),
              ),
              if (_selected != null || _customId.text.isNotEmpty)
                TextButton.icon(
                  onPressed: () => setState(() {
                    _selected = null;
                    _customId.clear();
                  }),
                  icon: const IchinoIcon(Icons.clear_rounded, size: 18),
                  label: const Text('Clear selection'),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _customId,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: (value) {
              if (value.trim().isNotEmpty && _selected != null) {
                setState(() => _selected = null);
              } else {
                setState(() {});
              }
            },
            decoration: const InputDecoration(
              labelText: 'Custom ID (optional)',
              helperText: 'Overrides the selection above',
            ),
          ),
          const SizedBox(height: 18),
          ResponsiveActionRow(
            first: QuantityStepper(controller: _quantity, label: 'Quantity to grant'),
            action: FilledButton.icon(
              onPressed: canIssue ? _send : null,
              icon: const IchinoIcon(Icons.auto_awesome_rounded, size: 18),
              label: Text(controller.busyWrite ? 'Writing…' : 'Send'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSide(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final snapshot = controller.snapshot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExpressiveCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  IchinoIcon(
                    Icons.inventory_2_rounded,
                    size: 20,
                    color: scheme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text('Already owned', style: theme.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 14),
              if (snapshot == null)
                Text(
                  'Sync account data to see how many you own.',
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                )
              else
                ..._kinds.map(
                  (kind) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            _kindLabel(kind),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          'Owned: ${_ownedCount(kind)}',
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
