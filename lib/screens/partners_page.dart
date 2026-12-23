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
      await showErrorSnack(context, 'Mapping is still loading', controller);
      return;
    }
    final picked = await showSearchPicker<PartnerInfo>(
      context,
      title: 'Choose a travel partner',
      items: mapping.partners,
      labelOf: (partner) => partner.name,
      subtitleOf: (partner) => 'ID #${partner.id} · ${partner.genre}',
      searchTextOf: (partner) =>
          '${partner.id} ${partner.name} ${partner.genre}',
      badgeOf: (partner) => '#${partner.id}',
      hintText: 'Search partners by name, ID or category…',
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
        await showErrorSnack(context, 'Custom partner ID must be a positive integer', controller);
        return;
      }
      partnerId = parsed;
    } else if (_selected != null) {
      partnerId = _selected!.id;
    } else {
      await showErrorSnack(context, 'Choose a travel partner or enter a custom ID', controller);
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
                    Text('New travel partner', style: theme.textTheme.titleLarge),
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
                      IchinoIcon(
                        Icons.touch_app_rounded,
                        color: scheme.outline,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No partner selected',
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
                              'Travel partner · ${partner.genre}${_owned(partner.id) ? ' · Already owned' : ''}',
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
                icon: const IchinoIcon(Icons.travel_explore_rounded, size: 18),
                label: const Text('Search mapping'),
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
              setState(() {
                if (value.trim().isNotEmpty) _selected = null;
              });
            },
            decoration: const InputDecoration(
              labelText: 'Custom partner ID (optional)',
              helperText: 'Overrides the selection above',
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canSend ? _send : null,
              icon: const IchinoIcon(Icons.group_add_rounded, size: 20),
              label: Text(controller.busyWrite ? 'Writing…' : 'Add travel partner'),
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
        child: Text('Loading mapping…', style: theme.textTheme.bodyMedium),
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
                    Text('Partner catalog', style: theme.textTheme.titleLarge),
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
              hintText: 'Filter by name, ID or category…',
              prefixIcon: const IchinoIcon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear filter',
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                      },
                      icon: const IchinoIcon(Icons.clear_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Text('Matches: ${partners.length}', style: theme.textTheme.labelMedium),
          const SizedBox(height: 8),
          if (partners.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text(
                  'No matching partners. Try a name or ID.',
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
                                label: 'Owned',
                                foreground: scheme.onSecondaryContainer,
                                background: scheme.secondaryContainer,
                              ),
                            ),
                          IchinoIcon(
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
