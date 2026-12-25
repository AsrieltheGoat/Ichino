import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/account_preview.dart';
import '../models/log_entry.dart';
import '../services/banapass_pairing.dart';
import '../services/card_login_client.dart';
import '../state/app_controller.dart';
import '../theme/ichino_theme.dart';
import '../utils/format.dart';
import '../widgets/card_login_dialog.dart';
import '../widgets/google_era.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/pickers.dart';
import '../widgets/qr_login_dialog.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.controller});

  final AppController controller;

  Future<void> _login(BuildContext context, CardMethod? method) async {
    if (controller.isPreviewOnly) {
      final ok = await controller.loginFromPreview();
      if (!context.mounted) return;
      showIchinoSnack(
        context,
        ok
            ? (controller.snapshot != null
                  ? 'Logged in and synced. Writes unlock in 60 seconds.'
                  : 'Logged in. Writes unlock in 60 seconds.')
            : (controller.logs.isEmpty
                  ? 'Login failed'
                  : controller.logs.first.message),
        error: !ok,
      );
      return;
    }

    final bool ok;
    if (method == null) {
      final request = await showQrLoginDialog(context);
      if (request == null || !context.mounted) return;
      ok = await controller.loginWithQr(
        request.qrContent,
        previewMode: request.previewMode,
      );
    } else {
      final pairing = method == CardMethod.banapass &&
              !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? BanapassPairing(await SharedPreferences.getInstance())
          : null;
      if (!context.mounted) return;
      final config = controller.config;
      final input = await showCardLoginDialog(
        context, method, config.cardEndpoint, pairing: pairing, config: config,
      );
      if (input == null || !context.mounted) return;
      if (controller.config != config) {
        showIchinoSnack(context, 'Settings changed. Scan again.', error: true);
        return;
      }
      ok = await controller.loginWithCard(input.card, previewMode: input.previewMode);
      if (ok && input.remember && pairing != null) {
        final saved = await pairing.remember(controller.config, input.card);
        if (!saved && context.mounted) {
          showIchinoSnack(context, 'Account loaded, but the shortcut was not saved.', error: true);
          return;
        }
      }
    }
    if (!context.mounted) return;
    final String message;
    if (!ok) {
      message = controller.logs.isEmpty
          ? 'Login failed'
          : controller.logs.first.message;
    } else if (controller.isPreviewOnly) {
      message = 'Preview loaded without calling UserLoginApi';
    } else {
      message = controller.snapshot != null
          ? 'Logged in and synced. Writes unlock in 60 seconds.'
          : 'Logged in. Writes unlock in 60 seconds.';
    }
    showIchinoSnack(context, message, error: !ok);
  }

  Future<void> _logout(BuildContext context) async {
    if (controller.isPreviewOnly) {
      controller.clearPreview();
      if (!context.mounted) return;
      showIchinoSnack(context, 'Exited preview mode');
      return;
    }
    final confirmed = await showIchinoConfirm(
      context,
      title: 'End this session?',
      body: 'The logout request will be sent 2 seconds after you confirm.',
      confirmLabel: 'Log out in 2 seconds',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    showIchinoSnack(context, 'Logging out. The request will be sent in 2 seconds.');
    final ok = await controller.logout();
    if (!context.mounted) return;
    showIchinoSnack(
      context,
      ok
          ? 'Logged out'
          : (controller.logs.isEmpty ? 'Logout failed' : controller.logs.first.message),
      error: !ok,
    );
  }

  Future<void> _refresh(BuildContext context) async {
    final ok = await controller.refreshSnapshot();
    if (!context.mounted) return;
    showIchinoSnack(
      context,
      ok ? 'Account data synced' : (controller.logs.first.message),
      error: !ok,
    );
  }

  Future<void> _destroyTickets(BuildContext context) async {
    final confirmed = await showIchinoConfirm(
      context,
      title: 'Discard unused regular tickets?',
      body: 'This clears all 2×, 3× and 5× tickets. Writes will resume once the tickets are cleared.',
      confirmLabel: 'Discard tickets',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await controller.destroyTickets();
    if (!context.mounted) return;
    showIchinoSnack(context, result.message, error: !result.ok);
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = controller.isLoggedIn;
    final isPreviewOnly = controller.isPreviewOnly;
    final snapshot = controller.snapshot;
    return PageFrame(
      children: <Widget>[
        if (isLoggedIn || isPreviewOnly) ...<Widget>[
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: controller.isBusy ? null : () => _logout(context),
                icon: IchinoIcon(
                  isPreviewOnly ? Icons.close_rounded : Icons.logout_rounded,
                  size: 18,
                ),
                label: Text(isPreviewOnly ? 'Exit preview' : 'Log out'),
              ),
              if (isLoggedIn)
                FilledButton.icon(
                  onPressed: controller.busyRefresh
                      ? null
                      : () => _refresh(context),
                  icon: const IchinoIcon(Icons.sync_rounded, size: 18),
                  label: Text(
                    controller.snapshot == null ? 'Sync account data' : 'Refresh account data',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        _HeroCard(
          controller: controller,
          onLogin: (method) => _login(context, method),
          onRefresh: () => _refresh(context),
        ),
        if (controller.preview != null) ...<Widget>[
          const SizedBox(height: 20),
          PreviewAccountCard(preview: controller.preview!),
        ],
        if (snapshot != null && snapshot.hasBlockingTickets) ...<Widget>[
          const SizedBox(height: 20),
          _TicketBlockCard(
            controller: controller,
            onDestroy: () => _destroyTickets(context),
          ),
        ],
        const SizedBox(height: 22),
        if (snapshot != null) ...<Widget>[
          AccountStatGrid(controller: controller),
          const SizedBox(height: 22),
        ],
        _ActivityCard(
          controller: controller,
          onMore: () => showLogSheet(context, controller),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.controller,
    required this.onLogin,
    required this.onRefresh,
  });

  final AppController controller;
  final ValueChanged<CardMethod?> onLogin;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller.clock,
      builder: (context, _) => _buildHero(context),
    );
  }

  Widget _buildHero(BuildContext context) {
    final theme = Theme.of(context);
    final extra = theme.extension<IchinoExtra>()!;
    final era = IchinoUiStyleScope.isGoogleEra(context);
    final active = controller.isLoggedIn;
    final previewOnly = controller.isPreviewOnly;
    final preview = controller.preview;
    final snapshot = controller.snapshot;
    final cooling = active && controller.inCooldown;
    final snapshotReady = active && snapshot != null;

    late String statusLabel;
    late Color statusFg;
    late Color statusBg;
    if (controller.busyLogout) {
      statusLabel = 'Logging out';
      statusFg = extra.heroLemon;
      statusBg = extra.heroLemon.withValues(alpha: 0.18);
    } else if (previewOnly) {
      statusLabel = 'Preview';
      statusFg = extra.heroAccent;
      statusBg = extra.heroAccent.withValues(alpha: 0.18);
    } else if (!active) {
      statusLabel = 'Logged out';
      statusFg = extra.heroLemon;
      statusBg = statusFg.withValues(alpha: 0.16);
    } else if (cooling) {
      statusLabel = 'Write cooldown';
      statusFg = extra.heroAccent;
      statusBg = extra.heroAccent.withValues(alpha: 0.18);
    } else {
      statusLabel = 'Online';
      statusFg = extra.heroMint;
      statusBg = extra.heroMint.withValues(alpha: 0.16);
    }

    final remaining = controller.cooldownRemaining;
    final progress = cooling
        ? (1 - remaining.inMilliseconds / 60000).clamp(0.0, 1.0)
        : 1.0;

    final String title;
    final String body;
    if (controller.busyLogout) {
      title = 'Ending this session…';
      body = '';
    } else if (previewOnly) {
      title = 'Preview loaded.';
      body = preview?.isLogin == true ? 'This account is in play. Only the player summary is available.' : '';
    } else if (!active) {
      title = 'Log in to get started.';
      body = '';
    } else if (cooling) {
      title = snapshot != null ? 'Account synced. Write cooldown active.' : 'Syncing account data. Write cooldown active.';
      body = '';
    } else if (snapshot == null) {
      title = 'Ready to sync account data.';
      body = '';
    } else if (controller.ticketBlocked) {
      title = 'Unused tickets are blocking writes.';
      body = '';
    } else {
      title = 'Ready to make changes.';
      body = '';
    }

    final inset = era ? 24.0 : 28.0;
    return Container(
      width: era ? double.infinity : null,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: extra.hero,
        borderRadius: BorderRadius.circular(era ? 28 : 36),
      ),
      child: Stack(
        children: <Widget>[
          if (era)
            const Positioned.fill(child: EraBackdrop())
          else
            Positioned.fill(
              child: CustomPaint(
                painter: _HeroBackdropPainter(
                  accent: extra.heroAccent,
                  mint: extra.heroMint,
                  lemon: extra.heroLemon,
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.all(inset),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 740;
                final left = _HeroLeft(
                  controller: controller,
                  statusLabel: statusLabel,
                  statusFg: statusFg,
                  statusBg: statusBg,
                  title: title,
                  body: body,
                  cooling: cooling,
                  progress: progress,
                  remaining: remaining,
                  snapshotReady: snapshotReady,
                  onLogin: onLogin,
                  onRefresh: onRefresh,
                );
                if (!active) {
                  if (!era || constraints.maxWidth < 600) return left;
                  return Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 14 : 0,
                      vertical: 16,
                    ),
                    child: left,
                  );
                }
                final panel = _HeroRatingPanel(controller: controller);
                if (!wide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[left, const SizedBox(height: 22), panel],
                  );
                }
                // Avoid IntrinsicHeight with stretch here. When text and Wrap tags on the left
                // wrap onto another line, the intrinsic height can be one line too short.
                // Let Row size itself to its children to prevent overflow.
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 7, child: left),
                    const SizedBox(width: 28),
                    SizedBox(width: 238, child: panel),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBackdropPainter extends CustomPainter {
  _HeroBackdropPainter({
    required this.accent,
    required this.mint,
    required this.lemon,
  });

  final Color accent;
  final Color mint;
  final Color lemon;

  @override
  void paint(Canvas canvas, Size size) {
    final accentPaint = Paint()..color = accent.withValues(alpha: 0.2);
    final mintPaint = Paint()..color = mint.withValues(alpha: 0.12);
    canvas.drawCircle(
      Offset(size.width * 0.92, -size.height * 0.18),
      size.height * 0.78,
      accentPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.04, size.height * 1.12),
      size.width * 0.34,
      mintPaint,
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 26
      ..color = lemon.withValues(alpha: 0.16);
    canvas.drawCircle(
      Offset(size.width * 0.7, size.height * 0.94),
      size.height * 0.46,
      ring,
    );
  }

  @override
  bool shouldRepaint(covariant _HeroBackdropPainter oldDelegate) =>
      oldDelegate.accent != accent ||
      oldDelegate.mint != mint ||
      oldDelegate.lemon != lemon;
}

class _HeroLeft extends StatelessWidget {
  const _HeroLeft({
    required this.controller,
    required this.statusLabel,
    required this.statusFg,
    required this.statusBg,
    required this.title,
    required this.body,
    required this.cooling,
    required this.progress,
    required this.remaining,
    required this.snapshotReady,
    required this.onLogin,
    required this.onRefresh,
  });

  final AppController controller;
  final String statusLabel;
  final Color statusFg;
  final Color statusBg;
  final String title;
  final String body;
  final bool cooling;
  final double progress;
  final Duration remaining;
  final bool snapshotReady;
  final ValueChanged<CardMethod?> onLogin;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extra = theme.extension<IchinoExtra>()!;
    final cream = extra.heroText;
    final era = IchinoUiStyleScope.isGoogleEra(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = era && screenWidth < 420;
    final headline = switch (screenWidth) {
      < 360 when era => theme.textTheme.headlineSmall,
      < 420 when era => theme.textTheme.headlineMedium,
      _ => theme.textTheme.headlineLarge,
    };
    final actionStyle = era
        ? null
        : FilledButton.styleFrom(
            backgroundColor: extra.heroText,
            foregroundColor: IchinoColors.ink,
          );
    final active = controller.isLoggedIn;
    final previewOnly = controller.isPreviewOnly;
    final loginOnly = era && !active && !previewOnly && !controller.busyLogout;
    final snapshot = controller.snapshot;
    final host =
        Uri.tryParse(controller.config.normalizedServerBaseUrl)?.host ?? '';
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (!loginOnly) ...[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: statusFg,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      statusLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: statusFg,
                        fontWeight: era ? FontWeight.w500 : FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (!era) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'SESSION STATUS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cream.withValues(alpha: 0.5),
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: compact ? 16 : 22),
        ],
        Text(
          title,
          style: headline?.copyWith(color: cream, height: era ? 1.25 : 1.1),
        ),
        if (loginOnly)
          const SizedBox(height: 16)
        else ...[
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: era ? 680 : 620),
            child: Text(
              body,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontSize: compact ? 15 : null,
                color: cream.withValues(alpha: 0.76),
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
        if (active && cooling)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Text(
                formatCountdown(remaining),
                style: theme.textTheme.displaySmall?.copyWith(
                  color: extra.heroAccent,
                  fontWeight: era ? FontWeight.w500 : FontWeight.w800,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 10,
                        color: extra.heroAccent,
                        backgroundColor: cream.withValues(alpha: 0.14),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          )
        else if (active && controller.busyLogout)
          Row(
            children: <Widget>[
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: extra.heroLemon,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Logging out in 2 seconds',
                style: theme.textTheme.labelLarge?.copyWith(color: cream),
              ),
            ],
          )
        else if (snapshotReady)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: extra.heroMint.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IchinoIcon(
                  Icons.verified_rounded,
                  color: extra.heroMint,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Writes enabled · Tickets are checked before each write',
                    style:
                        (compact
                                ? theme.textTheme.labelMedium
                                : theme.textTheme.labelLarge)
                            ?.copyWith(color: extra.heroMint),
                  ),
                ),
              ],
            ),
          )
        else if (active)
          FilledButton.icon(
            style: actionStyle,
            onPressed: controller.busyRefresh ? null : onRefresh,
            icon: const IchinoIcon(Icons.sync_rounded, size: 18),
            label: Text(controller.busyRefresh ? 'Syncing…' : 'Sync now'),
          )
        else
          _loginAction(context, era, actionStyle, cream),
        if (active || previewOnly) ...<Widget>[
          const SizedBox(height: 22),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _HeroMeta(
                icon: Icons.badge_outlined,
                label: 'ID ${controller.config.userId}',
              ),
              _HeroMeta(
                icon: Icons.location_on_outlined,
                label:
                    '${controller.config.regionName} · ${controller.config.placeName}',
              ),
              _HeroMeta(
                icon: Icons.cloud_outlined,
                label: host.isEmpty ? 'Custom endpoint' : host,
              ),
              if (snapshot != null)
                _HeroMeta(
                  icon: Icons.update_rounded,
                  label: 'Snapshot ${formatDateTimeShort(snapshot.refreshedAt)}',
                ),
            ],
          ),
        ],
      ],
    );

    if (!loginOnly) return content;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 44 : 48),
      child: content,
    );
  }

  Widget _loginAction(
    BuildContext context,
    bool era,
    ButtonStyle? style,
    Color foreground,
  ) {
    final preview = controller.isPreviewOnly;
    final button = FilledButton.icon(
      style: style,
      onPressed: controller.busyLogin ? null : () => onLogin(null),
      icon: controller.busyLogin
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : IchinoIcon(
              era && !preview
                  ? Icons.qr_code_scanner_rounded
                  : Icons.login_rounded,
              size: 18,
            ),
      label: Text(controller.busyLogin ? 'Logging in…' : (preview ? 'Log in to game server' : 'Log in')),
    );

    return Wrap(
      spacing: 12,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!preview && !controller.busyLogin)
          for (final method in [CardMethod.banapass, CardMethod.aime])
            FilledButton.icon(
              style: style,
              onPressed: () => onLogin(method),
              icon: IchinoIcon(
                method == CardMethod.aime ? Icons.nfc_rounded : Icons.credit_card_rounded,
                size: 18,
              ),
              label: Text(method.label),
            ),
        button,
      ],
    );
  }
}

class _HeroMeta extends StatelessWidget {
  const _HeroMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cream = theme.extension<IchinoExtra>()!.heroText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: cream.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IchinoIcon(icon, size: 14, color: cream.withValues(alpha: 0.65)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: cream.withValues(alpha: 0.82),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroRatingPanel extends StatelessWidget {
  const _HeroRatingPanel({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extra = theme.extension<IchinoExtra>()!;
    final cream = extra.heroText;
    final era = IchinoUiStyleScope.isGoogleEra(context);
    final snapshot = controller.snapshot;
    final active = controller.isLoggedIn;
    Widget child;
    if (snapshot != null) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              IchinoIcon(
                Icons.bolt_rounded,
                size: era ? 21 : 18,
                color: era ? theme.colorScheme.primary : extra.heroLemon,
              ),
              const SizedBox(width: 6),
              Text(
                'PLAYER RATING',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: cream.withValues(alpha: 0.62),
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${snapshot.playerRating}',
              style: theme.textTheme.displayMedium?.copyWith(
                color: cream,
                fontWeight: era ? FontWeight.w500 : FontWeight.w800,
                height: 1.0,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Preview rating ${snapshot.previewRating}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: extra.heroMint,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Divider(color: cream.withValues(alpha: 0.14)),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _PanelMetric(
                  value: '${snapshot.uniqueSongCount}',
                  label: 'Songs',
                ),
              ),
              Expanded(
                child: _PanelMetric(
                  value: '${snapshot.collectionCount}',
                  label: 'Collectibles',
                ),
              ),
              Expanded(
                child: _PanelMetric(
                  value: '${snapshot.partnerCount}',
                  label: 'Partners',
                ),
              ),
            ],
          ),
        ],
      );
    } else if (active) {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IchinoIcon(
            Icons.hourglass_top_rounded,
            size: 38,
            color: extra.heroLemon,
          ),
          const SizedBox(height: 16),
          Text(
            controller.busyRefresh ? 'Syncing' : 'Pending',
            style: theme.textTheme.headlineSmall?.copyWith(color: cream),
          ),
          const SizedBox(height: 8),
          Text(
            controller.busyRefresh ? 'Fetching account data…' : 'Select “Refresh account data” to load the player profile',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: cream.withValues(alpha: 0.7),
              height: 1.45,
            ),
          ),
        ],
      );
    } else {
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IchinoIcon(Icons.timer_outlined, size: 34, color: extra.heroAccent),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '60',
                style: theme.textTheme.displayMedium?.copyWith(
                  color: cream,
                  height: 1.0,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'sec',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: cream.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Required wait after login',
            style: theme.textTheme.bodyMedium?.copyWith(color: cream),
          ),
          const SizedBox(height: 6),
          Text(
            'All writes unlock when the countdown ends.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: cream.withValues(alpha: 0.65),
              height: 1.5,
            ),
          ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(22),
      constraints: const BoxConstraints(minHeight: 260),
      decoration: BoxDecoration(
        color: era
            ? theme.colorScheme.surfaceContainer.withValues(alpha: 0.7)
            : cream.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(era ? 24 : 28),
        border: Border.all(color: cream.withValues(alpha: era ? 0.06 : 0.14)),
      ),
      child: child,
    );
  }
}

class _PanelMetric extends StatelessWidget {
  const _PanelMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cream = theme.extension<IchinoExtra>()!.heroText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(value, style: theme.textTheme.titleLarge?.copyWith(color: cream)),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: cream.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}

class _TicketBlockCard extends StatelessWidget {
  const _TicketBlockCard({required this.controller, required this.onDestroy});

  final AppController controller;
  final VoidCallback onDestroy;

  static String _name(int id) {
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
    final tickets =
        controller.snapshot?.blockingTickets ?? const <Map<String, dynamic>>[];
    if (tickets.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 660;
          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  IchinoIcon(
                    Icons.warning_amber_rounded,
                    color: scheme.onErrorContainer,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Writes paused: unused regular tickets',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: scheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'You have unused 2×, 3× or 5× tickets. Inventory is checked before each write. Discard these tickets or use them in the game and refresh.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onErrorContainer.withValues(alpha: 0.82),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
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
                    background: scheme.error.withValues(alpha: 0.13),
                  );
                }).toList(),
              ),
            ],
          );
          final action = FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: controller.busyWrite ? null : onDestroy,
            icon: const IchinoIcon(Icons.delete_sweep_rounded, size: 18),
            label: Text(controller.busyWrite ? 'Discarding…' : 'Discard tickets'),
          );
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[info, const SizedBox(height: 16), action],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(child: info),
              const SizedBox(width: 20),
              action,
            ],
          );
        },
      ),
    );
  }
}

class PreviewAccountCard extends StatelessWidget {
  const PreviewAccountCard({super.key, required this.preview});

  final AccountPreview preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final healthy = preview.banState == 0;
    final tags = <Widget>[
      PillTag(label: 'Player: ${preview.displayName}', icon: Icons.person_rounded),
      PillTag(label: 'userID ${preview.userId}', icon: Icons.badge_outlined),
      PillTag(
        label: 'Rating ${preview.playerRating}',
        icon: Icons.bolt_rounded,
        foreground: scheme.primary,
        background: scheme.primaryContainer.withValues(alpha: 0.7),
      ),
      PillTag(
        label: preview.isNetMember ? 'Network member' : 'Non-member',
        icon: Icons.card_membership_rounded,
      ),
      if (preview.isInherit)
        const PillTag(label: 'Transferred account', icon: Icons.account_tree_rounded),
      PillTag(
        label: healthy ? 'Account in good standing' : 'Ban status: ${preview.banState}',
        icon: healthy ? Icons.verified_user_rounded : Icons.gpp_bad_rounded,
        foreground: healthy ? scheme.secondary : scheme.error,
        background:
            (healthy ? scheme.secondaryContainer : scheme.errorContainer)
                .withValues(alpha: 0.7),
      ),
      if (preview.lastLoginDate.isNotEmpty)
        PillTag(
          label: 'Last login: ${preview.lastLoginDate}',
          icon: Icons.history_rounded,
        ),
      if (preview.lastPlayDate.isNotEmpty)
        PillTag(
          label: 'Last played: ${preview.lastPlayDate}',
          icon: Icons.sports_esports_rounded,
        ),
    ];

    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IconBadge(
                icon: Icons.visibility_rounded,
                background: scheme.tertiaryContainer,
                foreground: scheme.onTertiaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Account preview', style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              PillTag(
                label: 'Read-only',
                icon: Icons.lock_outline_rounded,
                foreground: scheme.tertiary,
                background: scheme.tertiaryContainer.withValues(alpha: 0.7),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              for (final tag in tags)
                FittedBox(fit: BoxFit.scaleDown, child: tag),
            ],
          ),
          if (preview.errorId != 0) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              'GetUserPreviewApi errorID=${preview.errorId}',
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
            ),
          ],
        ],
      ),
    );
  }
}

class AccountStatGrid extends StatelessWidget {
  const AccountStatGrid({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot;
    if (snapshot == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final tiles = <Widget>[
      StatTile(
        label: 'Player rating',
        value: '${snapshot.playerRating}',
        icon: Icons.bolt_rounded,
        accent: scheme.primary,
        caption: 'Preview rating ${snapshot.previewRating}',
      ),
      StatTile(
        label: 'mai-Miles',
        value: '${snapshot.point}',
        icon: Icons.explore_rounded,
        accent: scheme.secondary,
        caption: 'Total: ${snapshot.totalPoint}',
      ),
      StatTile(
        label: 'Song scores',
        value: '${snapshot.musicCount}',
        icon: Icons.library_music_rounded,
        accent: scheme.tertiary,
        caption: 'Songs played: ${snapshot.uniqueSongCount}',
      ),
      StatTile(
        label: 'Collectibles / Partners',
        value: '${snapshot.collectionCount} / ${snapshot.partnerCount}',
        icon: Icons.auto_awesome_rounded,
        accent: const Color(0xFF1F4BFF),
        caption: 'Nameplates · Titles · Icons · Backgrounds / Partners',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 560
            ? 2
            : 2;
        const gap = 14.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: tiles
              .map((tile) => SizedBox(width: width, child: tile))
              .toList(),
        );
      },
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.controller, required this.onMore});

  final AppController controller;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final era = IchinoUiStyleScope.isGoogleEra(context);
    final logs = controller.logs.take(5).toList();
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(
                icon: Icons.bolt_rounded,
                background: Color(0xFFDCE6FF),
                foreground: Color(0xFF0B2A8A),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Recent activity', style: theme.textTheme.titleLarge),
                    if (!era) Text('Actions and requests', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              TextButton(onPressed: onMore, child: const Text('All logs')),
            ],
          ),
          const SizedBox(height: 16),
          if (logs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
              decoration: era
                  ? null
                  : BoxDecoration(
                      color: scheme.surfaceContainerHigh.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
              child: Column(
                children: <Widget>[
                  IchinoIcon(
                    Icons.inbox_rounded,
                    size: 30,
                    color: scheme.outline,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No activity yet',
                    style: era
                        ? theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          )
                        : theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            )
          else
            ...List<Widget>.generate(logs.length, (index) {
              final entry = logs[index];
              final visual = _activityVisual(entry.level, scheme);
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == logs.length - 1 ? 0 : 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: visual.color.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: IchinoIcon(
                        visual.icon,
                        size: 17,
                        color: visual.color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  entry.title,
                                  style: theme.textTheme.titleSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                formatClock(entry.time),
                                style: theme.textTheme.labelSmall,
                              ),
                            ],
                          ),
                          if (entry.message.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 2),
                            Text(
                              entry.message,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

({IconData icon, Color color}) _activityVisual(
  LogLevel level,
  ColorScheme scheme,
) {
  switch (level) {
    case LogLevel.success:
      return (icon: Icons.check_rounded, color: scheme.secondary);
    case LogLevel.warning:
      return (icon: Icons.priority_high_rounded, color: scheme.tertiary);
    case LogLevel.error:
      return (icon: Icons.error_outline_rounded, color: scheme.error);
    case LogLevel.api:
      return (icon: Icons.swap_horiz_rounded, color: scheme.primary);
    case LogLevel.info:
      return (icon: Icons.info_outline_rounded, color: scheme.secondary);
  }
}
