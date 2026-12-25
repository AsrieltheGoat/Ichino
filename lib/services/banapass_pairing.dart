import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_config.dart';
import 'card_login_client.dart';

/// A shortcut for the current account. A public NFC UID is not authentication.
class BanapassPairing {
  static const _key = 'banapass.pairing.v1';
  final SharedPreferences _prefs;

  BanapassPairing(this._prefs);

  bool get exists => _prefs.containsKey(_key);

  String _fingerprint(AppConfig config, String uid) => sha256.convert(utf8.encode(
    jsonEncode([
      config.sessionFingerprint,
      config.cardEndpoint,
      config.cardKey,
      config.powerOnGameId,
      uid.toUpperCase(),
    ]),
  )).toString();

  Future<bool> remember(AppConfig config, CardRequest card) async {
    if (!config.hasAccount || card.method != CardMethod.banapass ||
        card.error != null || card.data != config.accessCode) return false;
    return _prefs.setString(_key, _fingerprint(config, card.serial));
  }

  CardRequest? match(AppConfig config, String uid) {
    if (!config.hasAccount || config.cardEndpoint.isEmpty ||
        _prefs.getString(_key) != _fingerprint(config, uid)) return null;
    final card = CardRequest(CardMethod.banapass, config.accessCode, serial: uid);
    return card.error == null ? card : null;
  }

  Future<bool> forget() => _prefs.remove(_key);
}
