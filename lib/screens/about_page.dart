import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/ichino_theme.dart';
import '../widgets/google_era.dart';
import '../widgets/ichino_widgets.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const String appVersion = '2.0.0+20000';
  static const String gplVersion = 'GPL-3.0';
  static const String gplUrl = 'https://www.gnu.org/licenses/gpl-3.0.html';
  static const String iconResourceUrl =
      'https://assets2.lxns.net/maimai/icon/<iconId>.png';
  static const String aliasEndpoint =
      'https://maimai.lxns.net/api/v0/maimai/alias/list';
  static const String githubUrl = 'https://github.com/illusionobj/Ichino';

  Future<void> _openGithub(BuildContext context) async {
    final ok = await launchUrl(
      Uri.parse(githubUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!context.mounted) return;
    if (!ok) showIchinoSnack(context, 'Could not open GitHub link', error: true);
  }

  Future<void> _copy(BuildContext context, String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    showIchinoSnack(context, 'Copied: $label');
  }

  Future<void> _showLicenseSummary(BuildContext context) {
    const bullets = <String>[
      'You can run this program for any purpose, free of charge.',
      'You can read, study and modify the source code.',
      'You can redistribute original or modified versions.',
      'When distributing derivative works, provide the corresponding source code under GPL-3.0 and retain copyright and license notices.',
      'This software is provided “as is”, without any express or implied warranty.',
    ];
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final scheme = theme.colorScheme;
        return AlertDialog(
          icon: IchinoIcon(
            Icons.balance_rounded,
            color: scheme.primary,
            size: 30,
          ),
          title: const Text('GPL-3.0 license summary'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'This project is licensed under GPL-3.0.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final bullet in bullets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              bullet,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                height: 1.55,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    'For the full terms, see LICENSE and the official GNU page:',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    gplUrl,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.primary,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      children: <Widget>[
        const _AboutHero(),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 920;
            final license = _OpenSourceCard(
              onShowSummary: () => _showLicenseSummary(context),
              onCopyLink: () => _copy(context, gplUrl, 'GPL-3.0 license link'),
            );
            final resources = _ResourcesCard(
              onCopy: (text, label) => _copy(context, text, label),
              onOpenGithub: () => _openGithub(context),
            );
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  license,
                  const SizedBox(height: 18),
                  resources,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(flex: 10, child: license),
                const SizedBox(width: 18),
                Expanded(flex: 9, child: resources),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AboutHero extends StatelessWidget {
  const _AboutHero();

  static final _commit = rootBundle.loadString('assets/commit.txt');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final era = IchinoUiStyleScope.isGoogleEra(context);
    final isDark = theme.brightness == Brightness.dark;
    final base = isDark ? const Color(0xFF04060A) : IchinoColors.ink;
    final heroText = era
        ? theme.colorScheme.onSurface
        : const Color(0xFFF5F8FF);
    final accent = Color.lerp(base, const Color(0xFF1F4BFF), 0.42)!;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: era ? theme.colorScheme.surfaceContainerLow : null,
        gradient: era
            ? null
            : LinearGradient(
                colors: <Color>[base, accent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        borderRadius: BorderRadius.circular(era ? 28 : 34),
      ),
      child: Stack(
        children: <Widget>[
          if (era)
            const Positioned.fill(child: EraBackdrop())
          else
            Positioned(
              right: -70,
              top: -95,
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  color: const Color(0xFF6F93FF).withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const IchinoLogo(size: 58),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'About Ichino',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: heroText,
                              fontWeight: era
                                  ? FontWeight.w500
                                  : FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '約束ってさ、月じゃない星でしょう？',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: heroText.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    const _HeroBadge(
                      icon: Icons.sell_rounded,
                      label: 'Version ${AboutPage.appVersion}',
                    ),
                    FutureBuilder<String>(
                      future: _commit,
                      builder: (context, snapshot) => _HeroBadge(
                        icon: Icons.commit_rounded,
                        label: 'Commit ${snapshot.data ?? '—'}',
                      ),
                    ),
                    const _HeroBadge(
                      icon: Icons.code_rounded,
                      label: AboutPage.gplVersion,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final era = IchinoUiStyleScope.isGoogleEra(context);
    final heroText = era
        ? theme.colorScheme.onSurface
        : const Color(0xFFF5F8FF);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: era
            ? theme.colorScheme.surfaceContainerLow.withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: era
              ? heroText.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IchinoIcon(icon, size: 15, color: heroText.withValues(alpha: 0.86)),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: heroText,
              fontWeight: era ? FontWeight.w500 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenSourceCard extends StatelessWidget {
  const _OpenSourceCard({
    required this.onShowSummary,
    required this.onCopyLink,
  });

  final VoidCallback onShowSummary;
  final VoidCallback onCopyLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IconBadge(
                icon: Icons.balance_rounded,
                background: scheme.primaryContainer,
                foreground: scheme.onPrimaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Free and open source', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'GNU General Public License v3.0',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              PillTag(
                label: AboutPage.gplVersion,
                icon: Icons.verified_user_rounded,
                foreground: scheme.onPrimary,
                background: scheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _NoticeBox(
            icon: Icons.volunteer_activism_rounded,
            text:
                'Ichino is free and open source, licensed under GPL-3.0. '
                'You can use, study, modify and distribute it.',
            background: scheme.primaryContainer.withValues(alpha: 0.55),
            foreground: scheme.onPrimaryContainer,
          ),
          const SizedBox(height: 18),
          const _AboutRow(label: 'License', value: 'GPL-3.0'),
          const _AboutRow(
            label: 'Redistribution',
            value: 'When distributing this software or derivative works, follow GPL-3.0, provide the corresponding source code and keep the same license.',
          ),
          const _AboutRow(label: 'Full text', value: 'See LICENSE in the project root.'),
          const SizedBox(height: 4),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              FilledButton.icon(
                onPressed: onShowSummary,
                icon: const IchinoIcon(Icons.article_rounded, size: 18),
                label: const Text('View license summary'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResourcesCard extends StatelessWidget {
  const _ResourcesCard({required this.onCopy, required this.onOpenGithub});

  final void Function(String text, String label) onCopy;
  final VoidCallback onOpenGithub;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IconBadge(
                icon: Icons.auto_awesome_rounded,
                background: scheme.secondaryContainer,
                foreground: scheme.onSecondaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Resources and credits', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Player icons and song aliases come from LXNS.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ResourceTile(
            icon: Icons.code_rounded,
            title: 'GitHub repository',
            subtitle: 'Ichino source code and updates',
            url: AboutPage.githubUrl,
            tooltip: 'Copy GitHub link',
            onCopy: () => onCopy(AboutPage.githubUrl, 'GitHub link'),
            onOpen: onOpenGithub,
          ),
          const SizedBox(height: 10),
          _ResourceTile(
            icon: Icons.account_circle_rounded,
            title: 'Player icons',
            subtitle: 'Loaded using the account’s icon ID',
            url: AboutPage.iconResourceUrl,
            tooltip: 'Copy icon URL',
            onCopy: () => onCopy(AboutPage.iconResourceUrl, 'Icon URL'),
          ),
          const SizedBox(height: 10),
          _ResourceTile(
            icon: Icons.library_music_rounded,
            title: 'Song aliases',
            subtitle: 'Loaded during search and cached locally',
            url: AboutPage.aliasEndpoint,
            tooltip: 'Copy song alias API URL',
            onCopy: () => onCopy(AboutPage.aliasEndpoint, 'Song alias API URL'),
          ),
          const SizedBox(height: 16),
          Divider(color: scheme.outlineVariant.withValues(alpha: 0.55)),
          const SizedBox(height: 14),
          Text(
            'Additional thanks',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              PillTag(label: 'Flutter', icon: Icons.flutter_dash),
              PillTag(label: 'LXNS', icon: Icons.favorite_rounded),
              PillTag(label: 'GPL-3.0', icon: Icons.code_rounded),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({
    required this.icon,
    required this.text,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IchinoIcon(icon, color: foreground, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.url,
    required this.tooltip,
    required this.onCopy,
    this.onOpen,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String url;
  final String tooltip;
  final VoidCallback onCopy;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: IchinoIcon(icon, color: scheme.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    url,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.primary,
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onOpen != null)
            IconButton(
              tooltip: 'Open GitHub repository',
              onPressed: onOpen,
              icon: const IchinoIcon(Icons.open_in_new_rounded, size: 18),
            ),
          IconButton(
            tooltip: tooltip,
            onPressed: onCopy,
            icon: const IchinoIcon(Icons.copy_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
