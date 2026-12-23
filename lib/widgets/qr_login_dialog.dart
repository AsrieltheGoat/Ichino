import 'package:flutter/material.dart';

import '../services/aime_login_client.dart';
import 'ichino_icon.dart';

class QrLoginRequest {
  const QrLoginRequest({required this.qrContent, required this.previewMode});

  final String qrContent;
  final bool previewMode;
}

/// The login dialog accepts decoded QR data and offers optional preview mode.
Future<QrLoginRequest?> showQrLoginDialog(
  BuildContext context, {
  String initialValue = '',
}) {
  return showDialog<QrLoginRequest>(
    context: context,
    builder: (dialogContext) => _QrLoginDialog(initialValue: initialValue),
  );
}

class _QrLoginDialog extends StatefulWidget {
  const _QrLoginDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_QrLoginDialog> createState() => _QrLoginDialogState();
}

class _QrLoginDialogState extends State<_QrLoginDialog> {
  late final TextEditingController _qrController;
  bool _previewMode = false;

  @override
  void initState() {
    super.initState();
    _qrController = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _qrController.dispose();
    super.dispose();
  }

  bool get _canSubmit => _qrController.text.trim().isNotEmpty;

  void _submit() {
    final content = _qrController.text.trim();
    if (content.isEmpty) return;
    Navigator.of(context)
        .pop(QrLoginRequest(qrContent: content, previewMode: _previewMode));
  }

  String? get _formatError {
    final content = _qrController.text.trim();
    if (content.isEmpty) return null;
    try {
      AimeLoginClient.normalizeQr(content);
      return null;
    } on FormatException catch (error) {
      return error.message;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errorText = _formatError;
    return AlertDialog(
      icon: IchinoIcon(
        Icons.qr_code_scanner_rounded,
        color: theme.colorScheme.primary,
        size: 30,
      ),
      title: const Text('QR login'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _qrController,
                autofocus: true,
                minLines: 3,
                maxLines: 5,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  letterSpacing: 0.3,
                ),
                decoration: InputDecoration(
                  labelText: 'QR code data',
                  hintText: 'Paste the QR string (SGWC…) or URL',
                  helperMaxLines: 2,
                  errorText: errorText,
                  errorMaxLines: 2,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                value: _previewMode,
                onChanged: (value) =>
                    setState(() => _previewMode = value ?? false),
                title: const Text('Preview mode'),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _canSubmit ? _submit : null,
          child: const Text('Log in'),
        ),
      ],
    );
  }
}
