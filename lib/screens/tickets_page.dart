import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/account_snapshot.dart';
import '../models/mapping.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/pickers.dart';
import 'page_helpers.dart';

class TicketsPage extends StatefulWidget {
  const TicketsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<TicketsPage> createState() => _TicketsPageState();
}

class _TicketsPageState extends State<TicketsPage> {
  final TextEditingController _collectionQuantity = TextEditingController(
    text: '1',
  );
  final TextEditingController _customId = TextEditingController();
  int _standardTicket = 2;
  TicketInfo? _collectionTicket;

  AppController get controller => widget.controller;

  String _ticketKindLabel(String kind) {
    switch (kind) {
      case 'Paid':
        return 'Paid';
      case 'Event':
        return 'Event';
      case 'Free':
        return 'Free';
      case 'Link':
        return 'Collaboration';
      case 'ShopWeekly':
        return 'Weekly shop';
      case 'ShopChara':
        return 'Partner shop';
      default:
        return 'Other';
    }
  }

  String _ticketMeta(TicketInfo ticket) {
    final parts = <String>[_ticketKindLabel(ticket.kindName)];
    if (ticket.maxCount > 0) parts.add('Limit: ${ticket.maxCount}');
    return parts.join(' · ');
  }

  @override
  void dispose() {
    _collectionQuantity.dispose();
    _customId.dispose();
    super.dispose();
  }

  Future<void> _selectCollectionTicket() async {
    final mapping = controller.mapping;
    if (mapping == null) {
      showErrorSnack(context, 'Mapping is still loading', controller);
      return;
    }
    final picked = await showSearchPicker<TicketInfo>(
      context,
      title: 'Choose a collectible ticket',
      items: mapping.collectionTickets,
      labelOf: (ticket) => ticket.detail,
      subtitleOf: _ticketMeta,
      searchTextOf: (ticket) =>
          '${ticket.id} ${ticket.detail} ${_ticketKindLabel(ticket.kindName)}',
      badgeOf: (ticket) => '#${ticket.id}',
      hintText: 'Search tickets by name or ID…',
    );
    if (picked != null && mounted) {
      setState(() {
        _collectionTicket = picked;
        _customId.clear();
      });
    }
  }

  Future<void> _issueStandard() async {
    await runWrite(
      context,
      controller.issueTicket(ticketId: _standardTicket, quantity: 1),
    );
  }

  Future<void> _issueCollection() async {
    final quantity = readQuantity(context, _collectionQuantity, controller);
    if (quantity == null) return;
    final custom = _customId.text.trim();
    final int ticketId;
    if (custom.isNotEmpty) {
      final parsed = int.tryParse(custom);
      if (parsed == null) {
        await showErrorSnack(context, 'Custom ticket ID must be a positive integer', controller);
        return;
      }
      ticketId = parsed;
    } else if (_collectionTicket != null) {
      ticketId = _collectionTicket!.id;
    } else {
      await showErrorSnack(context, 'Choose a collectible ticket or enter a custom ID', controller);
      return;
    }
    if (kStandardTicketIds.contains(ticketId)) {
      await showErrorSnack(
        context,
        'Use Regular tickets for IDs 2, 3 and 5.',
        controller,
      );
      return;
    }
    await runWrite(
      context,
      controller.issueTicket(
        ticketId: ticketId,
        quantity: quantity,
        collection: true,
      ),
    );
  }

  Future<void> _destroyTickets() async {
    final confirmed = await showIchinoConfirm(
      context,
      title: 'Discard unused regular tickets?',
      body: 'This clears all 2×, 3× and 5× tickets. Writes will resume once the tickets are cleared.',
      confirmLabel: 'Discard tickets',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await runWrite(context, controller.destroyTickets());
  }

  String _standardName(int id) {
    switch (id) {
      case 2:
        return '2× ticket';
      case 3:
        return '3× ticket';
      case 5:
        return '5× ticket';
      default:
        return 'Ticket #$id';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocked =
        controller.snapshot?.blockingTickets ?? const <Map<String, dynamic>>[];
    final gate = controller.writeBlockedReason();
    final canIssue = gate == null && !controller.busyWrite;
    return PageFrame(
      children: <Widget>[
        SessionGateBanner(controller: controller),
        if (blocked.isNotEmpty) ...<Widget>[
          _BlockingTicketCard(
            tickets: blocked,
            busy: controller.busyWrite,
            onDestroy: _destroyTickets,
          ),
          const SizedBox(height: 18),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 860;
            final standard = _buildStandardCard(context, canIssue);
            final collection = _buildCollectionCard(context, canIssue);
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  standard,
                  const SizedBox(height: 18),
                  collection,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: standard),
                const SizedBox(width: 18),
                Expanded(child: collection),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        ExpressiveCard(
          padding: const EdgeInsets.all(22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IchinoIcon(
                Icons.shield_rounded,
                color: theme.colorScheme.secondary,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Unused 2×, 3× or 5× tickets block writes. Discard them to continue.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStandardCard(BuildContext context, bool canIssue) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mapping = controller.mapping;
    final ids = <int>[2, 3, 5];
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(icon: Icons.confirmation_number_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Regular tickets', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ...ids.map((id) {
            final info = mapping?.ticketById(id);
            final selected = _standardTicket == id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TicketOption(
                selected: selected,
                title: '${_standardName(id)}  #$id',
                subtitle: _ticketKindLabel(info?.kindName ?? 'Paid'),
                badgeColor: scheme.primaryContainer,
                badgeText:
                    '${id == 2
                        ? '2'
                        : id == 3
                        ? '3'
                        : '5'}×',
                onTap: () => setState(() => _standardTicket = id),
              ),
            );
          }),
          const SizedBox(height: 10),
          ResponsiveActionRow(
            first: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: <Widget>[
                  IchinoIcon(
                    Icons.looks_one_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Text('1 at a time', style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            action: FilledButton.icon(
              onPressed: canIssue ? _issueStandard : null,
              icon: const IchinoIcon(Icons.add_card_rounded, size: 18),
              label: Text(controller.busyWrite ? 'Writing…' : 'Send'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCollectionCard(BuildContext context, bool canIssue) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = _collectionTicket;
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(
                icon: Icons.card_giftcard_rounded,
                background: Color(0xFFDCE6FF),
                foreground: Color(0xFF0B2A8A),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Collectible tickets', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: selected == null
                  ? scheme.surfaceContainerHigh.withValues(alpha: 0.55)
                  : scheme.tertiaryContainer.withValues(alpha: 0.65),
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
                        child: Text('None selected', style: theme.textTheme.bodyMedium),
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
                              selected.detail,
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _ticketMeta(selected),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _selectCollectionTicket,
              icon: const IchinoIcon(Icons.travel_explore_rounded, size: 18),
              label: const Text('Browse mapping'),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _customId,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            onChanged: (_) {
              if (_customId.text.trim().isNotEmpty) {
                setState(() => _collectionTicket = null);
              }
            },
            decoration: const InputDecoration(
              labelText: 'Custom ticket ID (optional)',
              helperText: 'Overrides the selection above',
            ),
          ),
          const SizedBox(height: 14),
          ResponsiveActionRow(
            first: QuantityStepper(
              controller: _collectionQuantity,
              label: 'Quantity to grant',
            ),
            action: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.tertiary,
                foregroundColor: scheme.onTertiary,
              ),
              onPressed: canIssue ? _issueCollection : null,
              icon: const IchinoIcon(Icons.card_giftcard_rounded, size: 18),
              label: Text(controller.busyWrite ? 'Writing…' : 'Send'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketOption extends StatelessWidget {
  const _TicketOption({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeColor,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final String badgeText;
  final Color badgeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: selected
          ? scheme.primaryContainer.withValues(alpha: 0.55)
          : scheme.surfaceContainerHigh.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? scheme.primary : Colors.transparent,
              width: 1.6,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeText,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IchinoIcon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? scheme.primary : scheme.outline,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlockingTicketCard extends StatelessWidget {
  const _BlockingTicketCard({
    required this.tickets,
    required this.busy,
    required this.onDestroy,
  });

  final List<Map<String, dynamic>> tickets;
  final bool busy;
  final VoidCallback onDestroy;

  String _name(int id) {
    switch (id) {
      case 2:
        return '2× ticket';
      case 3:
        return '3× ticket';
      case 5:
        return '5× ticket';
      default:
        return 'Ticket #$id';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    IchinoIcon(
                      Icons.warning_amber_rounded,
                      color: scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Writes paused because you have unused regular tickets',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: tickets.map((ticket) {
                    final id = (ticket['itemId'] as num?)?.toInt() ?? 0;
                    final stock = (ticket['stock'] as num?)?.toInt() ?? 0;
                    return PillTag(
                      icon: Icons.confirmation_number_rounded,
                      label: '${_name(id)} × $stock',
                      foreground: scheme.onErrorContainer,
                      background: scheme.error.withValues(alpha: 0.14),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: busy ? null : onDestroy,
            icon: const IchinoIcon(Icons.delete_sweep_rounded, size: 18),
            label: Text(busy ? 'Processing…' : 'Discard tickets'),
          ),
        ],
      ),
    );
  }
}
