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
        return '称号';
      case 3:
        return '头像';
      case 1:
        return '姓名框';
      case 11:
        return '背景';
      default:
        return '收藏品';
    }
  }

  int _kindCount(int kind) =>
      controller.mapping?.collectionFor(kind).length ?? 0;

  int _ownedCount(int kind) =>
      controller.snapshot?.itemsOfKind(kind).length ?? 0;

  Future<void> _pickItem() async {
    final mapping = controller.mapping;
    if (mapping == null) {
      await showErrorSnack(context, 'A000 mapping 尚未加载完成', controller);
      return;
    }
    final allItems = mapping.collectionFor(_kind);
    final snapshot = controller.snapshot;
    final items = allItems
        .where((item) => !(snapshot?.ownsItem(_kind, item.id) ?? false))
        .toList();
    if (items.isEmpty) {
      await showErrorSnack(context, '当前分类的收藏品已全部拥有，没有可发放的条目', controller);
      return;
    }
    final picked = await showSearchPicker<CollectionItem>(
      context,
      title: '选择${_kindLabel(_kind)}',
      subtitle: '来自 A000 mapping · 共 ${items.length} 项',
      items: items,
      labelOf: (item) => item.name,
      subtitleOf: (item) =>
          'ID #${item.id} · 分类 ${item.genre.isEmpty ? '—' : item.genre}',
      searchTextOf: (item) => '${item.id} ${item.name} ${item.genre}',
      badgeOf: (item) => '#${item.id}',
      hintText: '搜索名称、ID 或分类…',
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
        await showErrorSnack(context, '自定义 ID 需为正整数', controller);
        return;
      }
      itemId = parsed;
    } else if (_selected != null) {
      itemId = _selected!.id;
    } else {
      await showErrorSnack(
        context,
        '请先从 mapping 选择一个收藏品，或填写自定义 ID',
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
                    Text('发放收藏品', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      '选择分类 → 筛选条目 → 自定义数量',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text('收藏品分类', style: theme.textTheme.labelMedium),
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
                      Icon(
                        Icons.touch_app_rounded,
                        color: scheme.outline,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '尚未选择${_kindLabel(_kind)} · 使用下方按钮从 mapping 挑选',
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
                              '${_kindLabel(_kind)} · 分类 ${selected.genre.isEmpty ? '—' : selected.genre}',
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
                icon: const Icon(Icons.travel_explore_rounded, size: 18),
                label: Text('从 mapping 选择${_kindLabel(_kind)}'),
              ),
              if (_selected != null || _customId.text.isNotEmpty)
                TextButton.icon(
                  onPressed: () => setState(() {
                    _selected = null;
                    _customId.clear();
                  }),
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  label: const Text('清空选择'),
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
              labelText: '自定义 ID（可留空）',
              helperText: '填写后优先于 mapping 选择，可输入尚未收录进 A000 的条目 ID',
            ),
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: QuantityStepper(
                  controller: _quantity,
                  label: '发放数量（累加到 stock）',
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: canIssue ? _send : null,
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(controller.busyWrite ? '写入中…' : '发送收藏品'),
              ),
            ],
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
                  Icon(
                    Icons.inventory_2_rounded,
                    size: 20,
                    color: scheme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text('账号内已持有', style: theme.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 14),
              if (snapshot == null)
                Text(
                  '登录并同步账号数据后，这里会显示已持有的收藏品数量。',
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
                          '${_ownedCount(kind)} 件',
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
