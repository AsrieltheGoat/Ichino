import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/card_login_client.dart';

typedef CardLoginInput = ({CardRequest card, bool previewMode});

Future<CardLoginInput?> showCardLoginDialog(
  BuildContext context,
  CardMethod initialMethod,
  String endpoint,
) {
  var method = initialMethod;
  var data = '';
  var serial = '';
  var scanCount = 0;
  var codeRevision = 0;
  final banapass = initialMethod == CardMethod.banapass;
  String? scanMessage;
  var preview = false;
  String? error;

  return showDialog<CardLoginInput>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final reader = method == CardMethod.aime;
        Future<void> scan() async {
          FocusScope.of(context).unfocus();
          try {
            final value = await const MethodChannel('ichino/nfc')
                .invokeMethod<String>('scan');
            if (!context.mounted || value == null) return;
            update(() {
              final previous = serial.replaceAll(RegExp(r'\s'), '').toUpperCase();
              final changed = banapass &&
                  previous.isNotEmpty &&
                  previous != value.toUpperCase();
              if (changed) {
                data = '';
                codeRevision++;
              }
              error = null;
              scanCount++;
              serial = '';
              if (value == 'felica') {
                scanMessage = banapass
                    ? 'FeliCa detected. This form requires a four-byte NFC-A serial.'
                    : 'FeliCa detected. Aime login still requires AccountS data from a compatible reader.';
              } else if (value == 'unsupported') {
                scanMessage = 'This card does not have a four-byte serial.';
              } else if (reader) {
                scanMessage = 'NFC-A detected. Switch to MIFARE and scan again to fill the serial.';
              } else {
                serial = value;
                scanMessage = banapass
                    ? 'NFC-A detected. Compare the serial with the UID in MIFARE Classic Tool.'
                    : 'Serial scanned. Enter the access code printed on this card.';
                if (changed) {
                  scanMessage = 'Different serial. Enter the printed code for this card.';
                }
              }
            });
          } on PlatformException catch (e) {
            if (context.mounted) {
              update(() => scanMessage = e.message ?? 'NFC scan failed.');
            }
          }
        }

        void submit() {
          final card = CardRequest(
            method,
            data,
            serial: banapass ? serial.replaceAll(RegExp(r'\s'), '') : serial,
          );
          if (card.error != null) {
            update(() => error = card.error);
            return;
          }
          Navigator.pop(context, (card: card, previewMode: preview));
        }

        return AlertDialog(
          title: Text(method.label),
          scrollable: true,
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  endpoint.isEmpty
                      ? 'Set the AimeDB server and key in Settings first.'
                      : 'AimeDB: $endpoint',
                ),
                if (initialMethod != CardMethod.banapass)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Use MIFARE card'),
                    value: !reader,
                    onChanged: (value) => update(() {
                      method = value ? CardMethod.mifare : CardMethod.aime;
                      data = serial = '';
                      scanMessage = null;
                      error = null;
                    }),
                  ),
                if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                  OutlinedButton.icon(
                    onPressed: scan,
                    icon: const Icon(Icons.nfc),
                    label: const Text('Scan NFC card'),
                  ),
                if (scanMessage != null) Text(scanMessage!),
                const SizedBox(height: 12),
                TextField(
                  key: ValueKey((method, codeRevision)),
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: reader
                      ? TextInputType.text
                      : TextInputType.number,
                  decoration: InputDecoration(
                    labelText: reader ? 'AccountS reader data' : 'Access code',
                    helperText: reader
                        ? 'Fresh 88-byte body in hex'
                        : banapass ? '20 digits printed on the card' : '20 digits',
                  ),
                  onChanged: (value) => data = value,
                ),
                if (!reader) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    key: ValueKey(scanCount),
                    initialValue: serial,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Card serial',
                      helperText: '8 hex digits in reader order',
                    ),
                    onChanged: (value) {
                      serial = value;
                      if (scanMessage != null) update(() => scanMessage = null);
                    },
                  ),
                ],
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Preview mode'),
                  value: preview,
                  onChanged: (value) => update(() => preview = value ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: endpoint.isEmpty ? null : submit,
              child: const Text('Log in'),
            ),
          ],
        );
      },
    ),
  );
}
