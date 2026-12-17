import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../state/app_controller.dart';
import '../theme/ichino_theme.dart';
import 'window_frame.dart';

class IchinoLogo extends StatelessWidget {
  const IchinoLogo({super.key, this.size = 46});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[IchinoColors.blue, IchinoColors.blueLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: IchinoColors.blue.withValues(alpha: 0.32),
            blurRadius: size * 0.45,
            offset: Offset(0, size * 0.14),
          ),
        ],
      ),
      child: CustomPaint(painter: _IchinoMarkPainter()),
    );
  }
}

class IchinoColors {
  static const Color blue = Color(0xFF1F4BFF);
  static const Color blueLight = Color(0xFF6F93FF);
  static const Color ink = Color(0xFF08090C);
}

class _IchinoMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = IchinoColors.ink
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final h = size.height;
    final barHeight = h * 0.14;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.2, h * 0.27, w * 0.42, barHeight),
        Radius.circular(barHeight),
      ),
      ink,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.2, h * 0.45, w * 0.6, barHeight),
        Radius.circular(barHeight),
      ),
      ink,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.2, h * 0.63, w * 0.32, barHeight),
        Radius.circular(barHeight),
      ),
      ink,
    );
    canvas.drawCircle(Offset(w * 0.72, h * 0.70), w * 0.085, ink);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final customChrome =
        kCustomWindowFrame && MediaQuery.sizeOf(context).width >= 1040;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 720;
        final horizontal = compact ? 20.0 : 36.0;
        final top = compact ? 16.0 : (customChrome ? kInlineChromeInset : 24.0);
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(horizontal, top, horizontal, 56),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
        );
      },
    );
  }
}

class ExpressiveCard extends StatelessWidget {
  const ExpressiveCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.color,
    this.onTap,
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    if (IchinoUiStyleScope.of(context) == IchinoUiStyle.miuix) {
      final miuix = MiuixTheme.of(context).colors;
      final cardColor = color ?? miuix.surfaceContainer;
      return MiuixCard(
        cornerRadius: borderRadius ?? 24,
        insideMargin: padding,
        colors: MiuixCardColors(
          color: cardColor,
          contentColor: color == null
              ? miuix.onSurfaceContainer
              : Theme.of(context).colorScheme.onSurface,
        ),
        onPressed: onTap,
        child: child,
      );
    }
    final card = Card(
      color: color,
      shape: borderRadius == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius!),
            ),
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return card;
    return Card(
      color: color,
      shape: borderRadius == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius!),
            ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class PillTag extends StatelessWidget {
  const PillTag({
    super.key,
    required this.label,
    this.icon,
    this.foreground,
    this.background,
  });

  final String label;
  final IconData? icon;
  final Color? foreground;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = foreground ?? scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: background ?? scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.background,
    this.foreground,
    this.size = 46,
  });

  final IconData icon;
  final Color? background;
  final Color? foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = background ?? scheme.primaryContainer;
    final useMiuix = IchinoUiStyleScope.of(context) == IchinoUiStyle.miuix;
    return Container(
      width: size,
      height: size,
      decoration: useMiuix
          ? ShapeDecoration(
              color: bg,
              shape: MiuixSquircleBorder(cornerRadius: size * 0.32),
            )
          : BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(size * 0.32),
            ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: size * 0.5,
        color: foreground ?? scheme.onPrimaryContainer,
      ),
    );
  }
}

/// 跟随界面风格切换 Material Switch 与 MiuiX Switch。
class IchinoSwitch extends StatelessWidget {
  const IchinoSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    if (IchinoUiStyleScope.of(context) == IchinoUiStyle.miuix) {
      return MiuixSwitch(
        value: value,
        onChanged: onChanged,
        enabled: onChanged != null,
      );
    }
    return Switch(value: value, onChanged: onChanged);
  }
}

class SessionGateBanner extends StatelessWidget {
  const SessionGateBanner({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller.clock,
      builder: (context, _) => _buildBanner(context),
    );
  }

  Widget _buildBanner(BuildContext context) {
    final reason = controller.writeBlockedReason();
    if (reason == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final warning = controller.ticketBlocked;
    final bg = warning ? scheme.errorContainer : scheme.secondaryContainer;
    final fg = warning ? scheme.onErrorContainer : scheme.onSecondaryContainer;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            warning ? Icons.warning_amber_rounded : Icons.timer_outlined,
            color: fg,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              reason,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.caption,
    this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? caption;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ExpressiveCard(
      padding: const EdgeInsets.all(18),
      color: scheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 18, color: accent ?? scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (caption != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              caption!,
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

void showIchinoSnack(
  BuildContext context,
  String message, {
  bool error = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: error ? scheme.error : null,
      duration: const Duration(seconds: 3),
    ),
  );
}

Future<bool> showIchinoConfirm(
  BuildContext context, {
  required String title,
  required String body,
  String confirmLabel = '确认发送',
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        icon: Icon(
          destructive
              ? Icons.warning_amber_rounded
              : Icons.help_outline_rounded,
          color: destructive ? scheme.error : scheme.primary,
          size: 30,
        ),
        title: Text(title),
        content: Text(body),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

Color heroColor(BuildContext context) =>
    Theme.of(context).extension<IchinoExtra>()?.hero ?? IchinoColors.ink;
