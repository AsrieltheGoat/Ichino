import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_config.dart';
import '../services/banapass_pairing.dart';
import '../services/card_login_client.dart';

typedef CardLoginInput = ({CardRequest card, bool previewMode, bool remember});

Future<CardLoginInput?> showCardLoginDialog(
  BuildContext context,
  CardMethod initialMethod,
  String endpoint, {
  BanapassPairing? pairing,
  AppConfig? config,
}) {
  var method = initialMethod;
  var data = '';
  var serial = '';
  var scanCount = 0;
  var codeRevision = 0;
  var autofilled = false;
  void clearCode() {
    data = '';
    autofilled = false;
    codeRevision++;
  }
  final banapass = initialMethod == CardMethod.banapass;
  var scanned = false;
  var remember = false;
  String? scanMessage;
  var preview = false;
  String? error;

  return showDialog<CardLoginInput>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final reader = method == CardMethod.aime;
        Future<void> scan({bool fillOnly = false}) async {
          FocusScope.of(context).unfocus();
          try {
            final value = await const MethodChannel('ichino/nfc')
                .invokeMethod<String>('scan');
            if (!context.mounted || value == null) return;
            if (banapass && config != null && endpoint.isNotEmpty) {
              final saved = pairing?.match(config, value);
              if (saved != null) {
                if (fillOnly) {
                  update(() {
                    serial = saved.serial;
                    data = saved.data;
                    scanCount++;
                    codeRevision++;
                    autofilled = true;
                    scanned = remember = false;
                    error = null;
                    scanMessage = 'UID and access code filled from your saved shortcut.';
                  });
                  return;
                }
                Navigator.pop(context, (card: saved, previewMode: preview, remember: false));
                return;
              }
            }
            update(() {
              scanned = false;
              remember = false;
              final previous = serial.replaceAll(RegExp(r'\s'), '').toUpperCase();
              final changed = banapass &&
                  previous.isNotEmpty &&
                  previous != value.toUpperCase();
              if (changed || autofilled) clearCode();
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
                scanned = banapass;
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
          Navigator.pop(context, (card: card, previewMode: preview, remember: scanned && remember));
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
                    label: Text(pairing?.exists == true
                        ? (preview ? 'Scan to preview' : 'Scan to log in')
                        : 'Scan NFC card'),
                  ),
                if (pairing != null && pairing.exists) ...[
                  TextButton(
                    onPressed: () => scan(fillOnly: true),
                    child: const Text('Scan to autofill'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final removed = await pairing.forget();
                      if (context.mounted) {
                        update(() {
                          if (removed && autofilled) clearCode();
                          scanMessage = removed
                              ? 'Card shortcut removed.'
                              : 'Could not remove card shortcut.';
                        });
                      }
                    },
                    child: const Text('Forget card shortcut'),
                  ),
                ],
                if (scanMessage != null) Text(scanMessage!),
                const SizedBox(height: 12),
                TextFormField(
                  key: ValueKey((method, codeRevision)),
                  initialValue: data,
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
                      if (scanMessage != null || scanned || autofilled) {
                        update(() {
                          if (autofilled) clearCode();
                          scanMessage = null;
                          scanned = remember = false;
                        });
                      }
                    },
                  ),
                ],
                if (scanned && pairing != null)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('Remember this card'),
                    subtitle: const Text('Future scans sign in on this phone. Use only on a private device.'),
                    value: remember,
                    onChanged: (value) => update(() => remember = value ?? false),
                  ),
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
