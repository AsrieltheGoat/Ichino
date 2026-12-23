import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../navigation.dart';
import '../state/app_controller.dart';
import '../theme/ichino_theme.dart';
import '../widgets/google_era.dart';
import 'about_page.dart';
import 'collections_page.dart';
import 'dashboard_page.dart';
import 'data_query_page.dart';
import 'entertainment_page.dart';
import 'opt_page.dart';
import 'partners_page.dart';
import 'settings_page.dart';
import 'songs_page.dart';
import 'stats_page.dart';
import 'tickets_page.dart';
import '../widgets/ichino_widgets.dart';
import '../widgets/pickers.dart';
import '../widgets/window_frame.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selected = IchinoNav.dashboard;

  AppController get controller => widget.controller;

  void _go(int index) {
    if (_selected == index) return;
    setState(() => _selected = index);
  }

  void _goFromDrawer(int index) {
    Navigator.of(context).pop();
    _go(index);
  }

  Future<void> _openLogs() => showLogSheet(context, controller);

  Widget _pageFor(int index) {
    switch (index) {
      case IchinoNav.collections:
        return CollectionsPage(controller: controller);
      case IchinoNav.tickets:
        return TicketsPage(controller: controller);
      case IchinoNav.partners:
        return PartnersPage(controller: controller);
      case IchinoNav.songs:
        return SongsPage(controller: controller);
      case IchinoNav.stats:
        return StatsPage(controller: controller);
      case IchinoNav.dataQuery:
        return DataQueryPage(controller: controller);
      case IchinoNav.entertainment:
        return EntertainmentPage(controller: controller);
      case IchinoNav.opt:
        return OptPage(controller: controller);
      case IchinoNav.settings:
        return SettingsPage(controller: controller);
      case IchinoNav.about:
        return const AboutPage();
      case IchinoNav.dashboard:
      default:
        return DashboardPage(controller: controller);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 1040;
        if (desktop) {
          return _buildDesktop(context, theme);
        }
        return _buildMobile(context, theme);
      },
    );
  }

  Widget _buildPageSwitcher() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 250),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final offset =
            Tween<Offset>(
              begin: const Offset(0.025, 0.012),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            );
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: offset, child: child),
        );
      },
      child: KeyedSubtree(
        key: ValueKey<int>(_selected),
        child: _pageFor(_selected),
      ),
    );
  }

  Widget _buildDesktop(BuildContext context, ThemeData theme) {
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Row(
          children: <Widget>[
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) => _buildSidebar(context),
            ),
            Expanded(
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: controller,
                        builder: (context, _) => _buildPageSwitcher(),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 18,
                    // Reserve space for the minimize, maximize and close buttons at the top right.
                    right: kCustomWindowFrame
                        ? kInlineChromeReservedWidth + 12
                        : 24,
                    child: AnimatedBuilder(
                      animation: controller,
                      builder: (context, _) {
                        if (!controller.isBusy ||
                            controller.busyLabel == null) {
                          return const SizedBox.shrink();
                        }
                        return _BusyPill(label: controller.busyLabel!);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobile(BuildContext context, ThemeData theme) {
    final bottomIndices = <int>[
      IchinoNav.dashboard,
      IchinoNav.collections,
      IchinoNav.tickets,
      IchinoNav.songs,
    ];
    final bottomIndex = bottomIndices.indexOf(_selected);
    final navIndex = bottomIndex >= 0 ? bottomIndex : 4;
    final useMiuix = IchinoUiStyleScope.of(context) == IchinoUiStyle.miuix;
    final destinations =
        <({IconData icon, IconData selectedIcon, String label})>[
          (
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: 'Overview',
          ),
          (
            icon: Icons.card_giftcard_outlined,
            selectedIcon: Icons.card_giftcard_rounded,
            label: 'Collectibles',
          ),
          (
            icon: Icons.confirmation_number_outlined,
            selectedIcon: Icons.confirmation_number_rounded,
            label: 'Tickets',
          ),
          (
            icon: Icons.library_music_outlined,
            selectedIcon: Icons.library_music_rounded,
            label: 'Songs',
          ),
          (
            icon: Icons.grid_view_rounded,
            selectedIcon: Icons.grid_view_rounded,
            label: 'More',
          ),
        ];
    void selectDestination(int index) {
      if (index == 4) {
        _scaffoldKey.currentState?.openDrawer();
      } else {
        _go(bottomIndices[index]);
      }
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: theme.colorScheme.surface,
      drawer: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => _buildDrawer(context),
      ),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 14,
        title: AnimatedBuilder(
          animation: controller,
          builder: (context, title) {
            if (!useMiuix &&
                controller.isBusy &&
                controller.busyLabel != null) {
              return _BusyPill(label: controller.busyLabel!);
            }
            return title!;
          },
          child: Row(
            children: <Widget>[
              const IchinoLogo(size: 34),
              const SizedBox(width: 10),
              Text('Ichino', style: theme.textTheme.titleLarge),
              const SizedBox(width: 6),
              Text('2.0.0', style: theme.textTheme.labelSmall),
            ],
          ),
        ),
        actions: <Widget>[
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) => IconButton(
              tooltip: 'Activity log',
              onPressed: _openLogs,
              icon: Badge(
                isLabelVisible: controller.logs.isNotEmpty,
                smallSize: 8,
                child: const IchinoIcon(Icons.receipt_long_rounded),
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (kCustomWindowFrame)
            const SizedBox(width: kInlineChromeReservedWidth),
        ],
      ),
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) => _buildPageSwitcher(),
              ),
            ),
          ),
          if (useMiuix)
            Positioned(
              top: 8,
              right: 16,
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  if (!controller.isBusy || controller.busyLabel == null) {
                    return const SizedBox.shrink();
                  }
                  return _BusyPill(label: controller.busyLabel!);
                },
              ),
            ),
        ],
      ),
      bottomNavigationBar: useMiuix
          ? MiuixNavigationBar(
              children: <Widget>[
                for (var i = 0; i < destinations.length; i++)
                  MiuixNavigationBarItem(
                    selected: navIndex == i,
                    onPressed: () => selectDestination(i),
                    icon: Icon(
                      navIndex == i
                          ? destinations[i].selectedIcon
                          : destinations[i].icon,
                    ),
                    label: destinations[i].label,
                    labelWidget: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(destinations[i].label, maxLines: 1),
                    ),
                  ),
              ],
            )
          : NavigationBar(
              selectedIndex: navIndex,
              onDestinationSelected: selectDestination,
              destinations: <NavigationDestination>[
                for (final item in destinations)
                  NavigationDestination(
                    icon: IchinoIcon(item.icon),
                    selectedIcon: IchinoIcon(item.selectedIcon, filled: true),
                    label: item.label,
                  ),
              ],
            ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final era = IchinoUiStyleScope.isGoogleEra(context);
    return Container(
      width: era ? 232 : 252,
      decoration: era
          ? null
          : BoxDecoration(
              color: scheme.surfaceContainerLow.withValues(alpha: 0.86),
              border: Border(
                right: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
            ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 16, 18),
            child: Row(
              children: <Widget>[
                IchinoLogo(size: era ? 38 : 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              'Ichino',
                              style: era
                                  ? theme.textTheme.headlineSmall
                                  : theme.textTheme.titleLarge,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (era)
                            Text('2.0.0', style: theme.textTheme.labelSmall)
                          else
                            textVersion(theme),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              children: <Widget>[
                for (
                  var index = 0;
                  index < IchinoNav.labels.length;
                  index++
                ) ...[
                  if (index == IchinoNav.entertainment)
                    const Divider(height: 24, indent: 16, endIndent: 16),
                  if (era && index == IchinoNav.settings)
                    const Divider(height: 28, indent: 16, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: _NavButton(
                      icon: IchinoNav.icons[index],
                      label: IchinoNav.labels[index],
                      selected: _selected == index,
                      onTap: () => _go(index),
                      badge:
                          index == IchinoNav.tickets && controller.ticketBlocked
                          ? Icons.error_rounded
                          : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
            child: Column(
              children: <Widget>[
                _NavButton(
                  icon: Icons.receipt_long_rounded,
                  label: 'Activity log · ${controller.logs.length}',
                  selected: false,
                  onTap: _openLogs,
                ),
                const SizedBox(height: 10),
                _SideStatus(controller: controller),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget textVersion(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '2.0.0',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontSize: 10,
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Drawer(
      backgroundColor: scheme.surfaceContainerLow,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Ichino 2.0.0', style: theme.textTheme.titleLarge),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close menu',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const IchinoIcon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: <Widget>[
                  for (var index = 0; index < IchinoNav.labels.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: _NavButton(
                        icon: IchinoNav.icons[index],
                        label: IchinoNav.labels[index],
                        selected: _selected == index,
                        onTap: () => _goFromDrawer(index),
                        badge:
                            index == IchinoNav.tickets &&
                                controller.ticketBlocked
                            ? Icons.error_rounded
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
              child: _SideStatus(controller: controller),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final era = IchinoUiStyleScope.isGoogleEra(context);
    final color = selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    return Material(
      color: selected ? scheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(era ? 32 : 18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: era ? 16 : 14,
            vertical: 12,
          ),
          child: Row(
            children: <Widget>[
              IchinoIcon(
                icon,
                size: era ? 23 : 21,
                color: color,
                filled: selected,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: era
                        ? (selected ? FontWeight.w600 : FontWeight.w400)
                        : (selected ? FontWeight.w800 : FontWeight.w600),
                  ),
                ),
              ),
              if (badge != null)
                IchinoIcon(badge!, size: 17, color: scheme.error)
              else if (selected && !era)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.onPrimaryContainer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideStatus extends StatelessWidget {
  const _SideStatus({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller.clock,
      builder: (context, _) => _buildStatus(context),
    );
  }

  Widget _buildStatus(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final era = IchinoUiStyleScope.isGoogleEra(context);
    final snapshot = controller.snapshot;
    final preview = controller.preview;
    final active = controller.isLoggedIn;
    final previewOnly = controller.isPreviewOnly;
    final showProfile = active || (previewOnly && preview != null);
    final cooling = active && controller.inCooldown;
    final label = controller.busyLogout
        ? 'Logging out · Wait 2 seconds'
        : previewOnly
        ? (preview?.isLogin == true ? 'Preview · In play' : 'Preview · Read-only')
        : !active
        ? 'Logged out'
        : cooling
        ? 'Write cooldown · ${formatCountdown(controller.cooldownRemaining)}'
        : controller.ticketBlocked
        ? 'Online · Tickets blocking writes'
        : 'Online · Writes enabled';
    final dotColor = previewOnly
        ? scheme.tertiary
        : !active
        ? scheme.outline
        : cooling
        ? (era ? scheme.primary : const Color(0xFF4F6EDB))
        : controller.ticketBlocked
        ? scheme.error
        : scheme.secondary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: era
            ? scheme.surfaceContainerLow
            : scheme.surfaceContainerHigh.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(era ? 24 : 20),
      ),
      child: showProfile
          ? Row(
              children: <Widget>[
                _UserAvatar(
                  iconId: snapshot?.userIconId ?? preview?.iconId ?? 0,
                  size: 38,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        snapshot?.userName ??
                            preview?.displayName ??
                            'Syncing account data…',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: era ? FontWeight.w500 : FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: <Widget>[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              label,
                              style: theme.textTheme.labelSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            )
          : Row(
              children: <Widget>[
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(label, style: theme.textTheme.labelMedium),
                      if (!era) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Ichino 2.0.0',
                          style: theme.textTheme.labelSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.iconId, required this.size});

  final int iconId;
  final double size;

  Widget _placeholder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: IchinoIcon(
        Icons.person,
        color: scheme.onPrimaryContainer,
        size: size * 0.62,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (iconId <= 0) return _placeholder(context);
    return ClipOval(
      child: Image.network(
        'https://assets2.lxns.net/maimai/icon/$iconId.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(context),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _placeholder(context);
        },
      ),
    );
  }
}

class _BusyPill extends StatelessWidget {
  const _BusyPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final era = IchinoUiStyleScope.isGoogleEra(context);
    return Material(
      color: era ? scheme.surfaceContainerLow : scheme.inverseSurface,
      elevation: era ? 3 : 6,
      shadowColor: era
          ? scheme.primary.withValues(alpha: 0.35)
          : Colors.black26,
      surfaceTintColor: era ? Colors.transparent : null,
      borderRadius: BorderRadius.circular(100),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (era)
              const EraBusyIndicator()
            else
              SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.onInverseSurface,
                ),
              ),
            const SizedBox(width: 10),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: era ? scheme.onSurface : scheme.onInverseSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
