import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/log_entry.dart';
import '../models/mapping.dart';
import '../services/opt_mapping_extractor.dart';
import '../services/opt_service.dart';
import '../state/app_controller.dart';
import '../utils/format.dart';
import '../widgets/ichino_widgets.dart';

class OptPage extends StatefulWidget {
  const OptPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<OptPage> createState() => _OptPageState();
}

class _OptPageState extends State<OptPage> {
  final TextEditingController _url = TextEditingController();
  AppController get controller => widget.controller;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _download() async {
    final raw = _url.text.trim();
    if (raw.isEmpty) {
      _snack('Enter an OPT download URL', error: true);
      return;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      _snack('Use an HTTP or HTTPS URL for the OPT download', error: true);
      return;
    }
    final result = await controller.downloadAndUnpackOpt(raw);
    if (!mounted) return;
    if (result == null) {
      _snack(controller.logs.first.message, error: true);
      return;
    }
    await _afterUnpack(result, local: false);
  }

  Future<void> _downloadFromDelivery() async {
    final result = await controller.downloadOptFromDelivery();
    if (!mounted) return;
    if (result == null) {
      _snack(controller.logs.first.message, error: true);
      return;
    }
    await _afterUnpack(result, local: false);
  }

  Future<void> _pickLocal() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Choose a local .opt file',
      type: FileType.custom,
      allowedExtensions: <String>['opt'],
    );
    if (picked == null) return;
    final path = picked.path;
    if (path == null) {
      _snack('Could not get the local file path', error: true);
      return;
    }
    final result = await controller.unpackLocalOpt(File(path));
    if (!mounted) return;
    if (result == null) {
      _snack(controller.logs.first.message, error: true);
      return;
    }
    await _afterUnpack(result, local: true);
  }

  Future<void> _afterUnpack(
    OptOperationResult result, {
    required bool local,
  }) async {
    if (!mounted) return;
    final code = result.header.optionCode.isEmpty
        ? result.header.gameId
        : result.header.optionCode;
    _snack(
      '${local ? 'Local OPT extracted' : 'OPT extracted'}: $code · ${result.fileCount} files',
    );
    final A000Mapping mapping;
    try {
      mapping = await OptMappingExtractor.extract(Directory(result.outputPath));
    } on Object catch (error) {
      controller.addLog(LogLevel.warning, 'Could not read OPT mapping', '$error');
      return;
    }
    if (!mounted || mapping.isEmpty) return;
    final summary = describeOptMapping(mapping);
    final confirmed = await showIchinoConfirm(
      context,
      title: 'Add to Ichino Mapping?',
      body: 'This OPT contains: $summary.\nThese entries will merge with the existing Ichino Mapping.',
      confirmLabel: 'Add to Ichino Mapping',
    );
    if (!confirmed || !mounted) return;
    final ok = await controller.importOptMapping(mapping);
    if (!mounted) return;
    _snack(
      ok ? 'Added to Ichino Mapping: $summary' : controller.logs.first.message,
      error: !ok,
    );
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    showIchinoSnack(context, message, error: error);
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _snack('Copied: $label');
  }

  @override
  Widget build(BuildContext context) {
    final busy = controller.busyOpt;
    final last = controller.lastOpt;
    final fraction = controller.optFraction;
    return PageFrame(
      children: <Widget>[
        if (last != null && !busy) ...<Widget>[
          _buildResult(context, last),
          const SizedBox(height: 18),
        ],
        _buildDownloadCard(context, busy, fraction),
      ],
    );
  }

  Widget _buildDownloadCard(BuildContext context, bool busy, double? fraction) {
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
                icon: Icons.cloud_download_rounded,
                background: Color(0xFFDCE6FF),
                foreground: Color(0xFF0B2A8A),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Get OPT', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Save to ichino_opt/ and extract automatically',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _url,
            enabled: !busy,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'OPT download URL',
              hintText: 'https://example.com/SDGB_A061_20261216000000_0.opt',
              prefixIcon: IchinoIcon(Icons.link_rounded),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              FilledButton.icon(
                onPressed: busy ? null : _download,
                icon: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const IchinoIcon(Icons.cloud_download_rounded, size: 20),
                label: Text(busy ? 'Processing…' : 'Download and extract'),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : _downloadFromDelivery,
                icon: const IchinoIcon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('Get from PowerOn'),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : _pickLocal,
                icon: const IchinoIcon(Icons.folder_open_rounded, size: 18),
                label: const Text('Choose a local .opt file'),
              ),
            ],
          ),
          if (busy) ...<Widget>[
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          controller.optPhase.isEmpty
                              ? 'Preparing…'
                              : controller.optPhase,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        fraction == null
                            ? formatBytes(controller.optCurrent)
                            : '${(fraction * 100).clamp(0, 100).toStringAsFixed(1)}%',
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: fraction,
                      minHeight: 10,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    fraction == null && controller.optPhase.contains('Extracting')
                        ? 'Written: ${formatBytes(controller.optCurrent)}'
                        : 'Received: ${formatBytes(controller.optCurrent)}${controller.optTotal != null ? ' / ${formatBytes(controller.optTotal!)}' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResult(BuildContext context, OptOperationResult result) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final header = result.header;
    final code = header.optionCode.isEmpty ? header.gameId : header.optionCode;
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      color: scheme.secondaryContainer.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const IconBadge(
                icon: Icons.task_alt_rounded,
                background: Color(0xFF1F4BFF),
                foreground: Color(0xFFFFFFFF),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Extraction complete', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'game_id ${header.gameId} · Option code $code · Part ${header.sequenceNumber} · Built ${header.builtAt}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PillTag(
                icon: Icons.inventory_2_rounded,
                label:
                    '${result.fileCount} files / ${formatBytes(result.totalBytes)}',
                foreground: scheme.onSecondaryContainer,
                background: scheme.surfaceContainerLowest,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _resultRow(context, 'Output folder', result.outputPath, copyLabel: 'Output folder'),
          _resultRow(context, 'Downloaded file', result.savedFile.path, copyLabel: 'File path'),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLowest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                IchinoIcon(
                  Icons.drive_file_move_rounded,
                  size: 20,
                  color: scheme.secondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Rename the folder to $code and move it to Package/Sinmai_Data/StreamingAssets/. Extracted ${result.directoryCount} subfolders and ${result.fileCount} files.',
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultRow(
    BuildContext context,
    String label,
    String value, {
    required String copyLabel,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: theme.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  SelectableText(
                    value,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Copy: $copyLabel',
              onPressed: () => _copy(value, copyLabel),
              icon: const IchinoIcon(Icons.copy_rounded, size: 19),
            ),
          ],
        ),
      ),
    );
  }
}
