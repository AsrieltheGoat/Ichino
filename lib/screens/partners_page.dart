import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/mapping.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/pickers.dart';
import 'page_helpers.dart';

class PartnersPage extends StatefulWidget {
  const PartnersPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<PartnersPage> createState() => _PartnersPageState();
}

class _PartnersPageState extends State<PartnersPage> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _customId = TextEditingController();
  PartnerInfo? _selected;

  AppController get controller => widget.controller;

  @override
  void dispose() {
    _search.dispose();
    _customId.dispose();
    super.dispose();
  }

  bool _owned(int partnerId) =>
      controller.snapshot
          ?.itemsOfKind(10)
          .any((item) => (item['itemId'] as num?)?.toInt() == partnerId) ??
      false;

  Future<void> _pickFromSheet() async {
    final mapping = controller.mapping;
    if (mapping == null) {
      await showErrorSnack(context, 'A000 mapping 尚未加载完成', controller);
      return;
    }
    final picked = await showSearchPicker<PartnerInfo>(
      context,
      title: '选择旅行伙伴',
      subtitle: '来自 A000/partner 的 ${mapping.partners.length} 位伙伴',
      items: mapping.partners,
      labelOf: (partner) => partner.name,
      subtitleOf: (partner) => 'ID #${partner.id} · ${partner.genre}',
      searchTextOf: (partner) =>
          '${partner.id} ${partner.name} ${partner.genre}',
      badgeOf: (partner) => '#${partner.id}',
      hintText: '搜索伙伴名称、ID 或分类…',
    );
    if (picked != null && mounted) {
      setState(() {
        _selected = picked;
        _customId.clear();
      });
    }
  }

  void _selectPartner(PartnerInfo partner) {
    setState(() {
      _selected = partner;
      _customId.clear();
    });
  }

  Future<void> _send() async {
    final custom = _customId.text.trim();
    final int partnerId;
    if (custom.isNotEmpty) {
      final parsed = int.tryParse(custom);
      if (parsed == null || parsed <= 0) {
        await showErrorSnack(context, '自定义伙伴 ID 需为正整数', controller);
        return;
      }
      partnerId = parsed;
    } else if (_selected != null) {
      partnerId = _selected!.id;
    } else {
      await showErrorSnack(context, '请先选择一位旅行伙伴，或填写自定义 ID', controller);
      return;
    }
    await runWrite(context, controller.addPartner(partnerId));
  }

  @override
  Widget build(BuildContext context) {
    final canSend =
        controller.writeBlockedReason() == null && !controller.busyWrite;
    final partner = _selected;
    return PageFrame(
      children: <Widget>[
        SessionGateBanner(controller: controller),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 880;
            final editor = _buildEditor(context, partner, canSend);
            final list = _buildPartnerList(context);
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[editor, const SizedBox(height: 18), list],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(flex: 5, child: editor),
                const SizedBox(width: 18),
                Expanded(flex: 7, child: list),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildEditor(
    BuildContext context,
    PartnerInfo? partner,
    bool canSend,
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
                    Text('新的旅行搭档', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      '选择或自定义 → 写入 itemKind=10',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: partner == null
                  ? scheme.surfaceContainerHigh.withValues(alpha: 0.55)
                  : scheme.secondaryContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(20),
            ),
            child: partner == null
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
                          '尚未选择伙伴 · 从右侧列表或下方 mapping 选择',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: <Widget>[
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '#${partner.id}',
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              partner.name,
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '旅行伙伴 · ${partner.genre}${_owned(partner.id) ? ' · 账号已持有' : ''}',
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
                onPressed: _pickFromSheet,
                icon: const Icon(Icons.travel_explore_rounded, size: 18),
                label: const Text('从 mapping 搜索选择'),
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
              setState(() {
                if (value.trim().isNotEmpty) _selected = null;
              });
            },
            decoration: const InputDecoration(
              labelText: '自定义伙伴 ID（可留空）',
              helperText: '填写后优先于列表选择；例如 A000 尚未收录的新伙伴 ID',
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '伙伴固定以 stock=1 发放，不改动亲密度（userIntimateList）与角色（characterList）数据。',
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canSend ? _send : null,
              icon: const Icon(Icons.group_add_rounded, size: 20),
              label: Text(controller.busyWrite ? '写入中…' : '增加旅行伙伴'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPartnerList(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mapping = controller.mapping;
    if (mapping == null) {
      return ExpressiveCard(
        padding: const EdgeInsets.all(24),
        child: Text('A000 mapping 加载中…', style: theme.textTheme.bodyMedium),
      );
    }
    final query = _search.text.trim().toLowerCase();
    final partners = query.isEmpty
        ? mapping.partners
        : mapping.partners
              .where(
                (partner) => '${partner.id} ${partner.name} ${partner.genre}'
                    .toLowerCase()
                    .contains(query),
              )
              .toList();
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(icon: Icons.groups_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('A000 伙伴图鉴', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'name / genre 来自 Partner.xml · 点击即可选择',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: '筛选名称、ID 或分类…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: '清空筛选',
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.clear_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Text('${partners.length} 位匹配', style: theme.textTheme.labelMedium),
          const SizedBox(height: 8),
          if (partners.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text(
                  '没有匹配的伙伴，试试名称或 ID',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            )
          else
            ...partners.map((item) {
              final selected = _selected?.id == item.id;
              final owned = _owned(item.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: selected
                      ? scheme.primaryContainer.withValues(alpha: 0.55)
                      : scheme.surfaceContainerHigh.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _selectPartner(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? scheme.primary : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerLowest,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${item.id}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  item.name,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'partner #${item.id} · ${item.genre}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (owned)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: PillTag(
                                label: '已持有',
                                foreground: scheme.onSecondaryContainer,
                                background: scheme.secondaryContainer,
                              ),
                            ),
                          Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: selected ? scheme.primary : scheme.outline,
                            size: 22,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
