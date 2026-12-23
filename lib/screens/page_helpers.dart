import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/log_entry.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';

Future<void> runWrite(BuildContext context, Future<WriteResult> future) async {
  final result = await future;
  if (!context.mounted) return;
  showIchinoSnack(context, result.message, error: !result.ok);
}

Future<void> showErrorSnack(
  BuildContext context,
  String message,
  AppController controller,
) async {
  if (!context.mounted) return;
  showIchinoSnack(context, message, error: true);
  controller.addLog(LogLevel.warning, 'Input validation failed', message);
}

int? readQuantity(
  BuildContext context,
  TextEditingController controller,
  AppController app,
) {
  final value = int.tryParse(controller.text.trim());
  if (value == null || value < 1) {
    showErrorSnack(context, 'Quantity must be a positive integer', app);
    return null;
  }
  if (value > 1000000000) {
    showErrorSnack(context, 'Maximum quantity per request: 1,000,000,000', app);
    return null;
  }
  return value;
}

/// Stack the quantity control and main button on narrow screens. Keep them side by side on wide screens.
class ResponsiveActionRow extends StatelessWidget {
  const ResponsiveActionRow({
    super.key,
    required this.first,
    required this.action,
    this.gap = 12,
    this.breakpoint = 460,
  });

  final Widget first;
  final Widget action;
  final double gap;
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < breakpoint) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              first,
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: action),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(child: first),
            SizedBox(width: gap),
            action,
          ],
        );
      },
    );
  }
}

class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.controller,
    this.min = 1,
    this.max = 1000000000,
    this.label = 'Quantity',
    this.onChanged,
  });

  final TextEditingController controller;
  final int min;
  final int max;
  final String label;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    void bump(int delta) {
      final current = int.tryParse(controller.text.trim()) ?? min;
      var next = current + delta;
      if (next < min) next = min;
      if (next > max) next = max;
      controller.text = '$next';
      onChanged?.call(next);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: theme.textTheme.labelMedium),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            _RoundButton(
              icon: Icons.remove_rounded,
              background: scheme.surfaceContainerHigh,
              foreground: scheme.onSurface,
              onTap: () => bump(-1),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: (value) {
                  final parsed = int.tryParse(value);
                  if (parsed != null) onChanged?.call(parsed);
                },
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _RoundButton(
              icon: Icons.add_rounded,
              background: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
              onTap: () => bump(1),
            ),
          ],
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: IchinoIcon(icon, size: 20, color: foreground),
        ),
      ),
    );
  }
}
