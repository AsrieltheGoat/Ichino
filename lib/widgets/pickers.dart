import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/log_entry.dart';
import '../state/app_controller.dart';
import '../utils/format.dart';
import 'ichino_icon.dart';

Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<T> items,
  required String Function(T) labelOf,
  required String Function(T) subtitleOf,
  String? Function(T)? searchTextOf,
  String? Function(T)? badgeOf,
  String hintText = '搜索名称、ID 或分类…',
  String emptyText = '没有匹配项',
}) async {
  final searchController = TextEditingController();
  final result = await showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final query = searchController.text.trim().toLowerCase();
          final filtered = query.isEmpty
              ? items
              : items.where((item) {
                  final haystack =
                      '${searchTextOf?.call(item) ?? labelOf(item)} ${subtitleOf(item)}'
                          .toLowerCase();
                  return haystack.contains(query);
                }).toList();
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.84,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(title, style: theme.textTheme.headlineSmall),
                              if (subtitle != null) ...<Widget>[
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: '关闭',
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: const IchinoIcon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: searchController,
                      autofocus: false,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        hintText: hintText,
                        prefixIcon: const IchinoIcon(Icons.search_rounded),
                        suffixIcon: searchController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: '清空',
                                onPressed: () {
                                  searchController.clear();
                                  setSheetState(() {});
                                },
                                icon: const IchinoIcon(Icons.clear_rounded),
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${filtered.length} 项',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  IchinoIcon(
                                    Icons.travel_explore_rounded,
                                    size: 42,
                                    color: scheme.outline,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    emptyText,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (context, index) {
                                final item = filtered[index];
                                final badge = badgeOf?.call(item);
                                return Material(
                                  color: scheme.surfaceContainerHigh.withValues(
                                    alpha: 0.6,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () =>
                                        Navigator.of(sheetContext).pop(item),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          if (badge != null) ...<Widget>[
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: scheme.primaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                badge,
                                                style: theme
                                                    .textTheme
                                                    .labelMedium
                                                    ?.copyWith(
                                                      color: scheme
                                                          .onPrimaryContainer,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                          ],
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: <Widget>[
                                                Text(
                                                  labelOf(item),
                                                  style: theme
                                                      .textTheme
                                                      .titleMedium,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  subtitleOf(item),
                                                  style:
                                                      theme.textTheme.bodySmall,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          IchinoIcon(
                                            Icons.add_circle_outline_rounded,
                                            color: scheme.primary,
                                            size: 22,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
  searchController.dispose();
  return result;
}

Future<void> showLogSheet(BuildContext context, AppController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final theme = Theme.of(context);
          final scheme = theme.colorScheme;
          final logs = controller.logs;
          return SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.82,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('活动日志', style: theme.textTheme.headlineSmall),
                            const SizedBox(height: 4),
                            Text(
                              '${logs.length} 条记录 · 最新在前',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '复制日志',
                        onPressed: logs.isEmpty
                            ? null
                            : () {
                                final text = logs
                                    .map(
                                      (entry) =>
                                          '${formatClock(entry.time)} [${entry.level.name}] ${entry.title}: ${entry.message}',
                                    )
                                    .join('\n');
                                Clipboard.setData(ClipboardData(text: text));
                                ScaffoldMessenger.of(sheetContext).showSnackBar(
                                  const SnackBar(content: Text('日志已复制')),
                                );
                              },
                        icon: const IchinoIcon(Icons.copy_rounded),
                      ),
                      IconButton(
                        tooltip: '清空日志',
                        onPressed: logs.isEmpty ? null : controller.clearLogs,
                        icon: const IchinoIcon(Icons.delete_sweep_outlined),
                      ),
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const IchinoIcon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: logs.isEmpty
                        ? Center(
                            child: Text(
                              '还没有活动记录',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: logs.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final entry = logs[index];
                              final style = _logStyle(entry.level, scheme);
                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHigh.withValues(
                                    alpha: 0.6,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    IchinoIcon(
                                      style.icon,
                                      color: style.color,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Row(
                                            children: <Widget>[
                                              Expanded(
                                                child: Text(
                                                  entry.title,
                                                  style: theme
                                                      .textTheme
                                                      .titleSmall,
                                                ),
                                              ),
                                              Text(
                                                formatClock(entry.time),
                                                style:
                                                    theme.textTheme.labelSmall,
                                              ),
                                            ],
                                          ),
                                          if (entry
                                              .message
                                              .isNotEmpty) ...<Widget>[
                                            const SizedBox(height: 4),
                                            Text(
                                              entry.message,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                    height: 1.45,
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

({IconData icon, Color color}) _logStyle(LogLevel level, ColorScheme scheme) {
  switch (level) {
    case LogLevel.success:
      return (icon: Icons.check_circle_rounded, color: scheme.secondary);
    case LogLevel.warning:
      return (icon: Icons.warning_amber_rounded, color: scheme.tertiary);
    case LogLevel.error:
      return (icon: Icons.error_rounded, color: scheme.error);
    case LogLevel.api:
      return (icon: Icons.swap_horiz_rounded, color: scheme.primary);
    case LogLevel.info:
      return (icon: Icons.info_rounded, color: scheme.outline);
  }
}
