import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pointycastle/export.dart' show AESEngine, KeyParameter;

import '../models/app_config.dart';
import 'aime_login_client.dart';

enum CardMethod {
  banapass('Banapass (AccountEx)', 15, 16),
  aime('Aime (AccountS)', 17, 18),
  mifare('Aime (MIFARE)', 4, 6);

  const CardMethod(this.label, this.command, this.reply);
  final String label;
  final int command;
  final int reply;
}

class CardRequest {
  CardRequest(this.method, String input, {String serial = ''})
    : data = input.replaceAll(RegExp(r'\s'), ''),
      serial = serial.trim();

  final CardMethod method;
  final String data;
  final String serial;

  String? get error {
    if (method == CardMethod.aime) {
      return RegExp(r'^[a-fA-F0-9]{176}$').hasMatch(data)
          ? null
          : 'Enter the 88-byte AccountS reader body as 176 hex digits.';
    }
    if (!RegExp(r'^[0-9]{20}$').hasMatch(data)) {
      return 'Enter a 20-digit access code.';
    }
    if (!RegExp(r'^[a-fA-F0-9]{8}$').hasMatch(serial)) {
      return 'Enter the 8-digit hexadecimal card serial.';
    }
    return null;
  }

  Uint8List get body {
    final problem = error;
    if (problem != null) throw FormatException(problem);
    // AccountS forwards the reader's fresh challenge and MAC for server validation.
    // The other methods pack the decimal access code as BCD.
    final hex = switch (method) {
      CardMethod.aime => data,
      CardMethod.banapass => '${data}0294$serial',
      CardMethod.mifare => '${data}0194$serial',
    };
    return Uint8List.fromList([
      for (var i = 0; i < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ]);
  }
}

class CardLoginClient {
  static const _timeout = Duration(seconds: 12);
  static const _header = 32;
  static const _magic = 0xa13e;

  Future<({int userId, String accessCode})> lookup(
    AppConfig config,
    CardRequest request,
  ) async {
    final endpoint = Uri.tryParse('tcp://${config.cardEndpoint}');
    if (endpoint == null ||
        endpoint.host.isEmpty ||
        !endpoint.hasPort ||
        endpoint.port < 1 ||
        endpoint.port > 65535 ||
        endpoint.path.isNotEmpty ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.hasQuery ||
        endpoint.hasFragment) {
      throw const FormatException(
        'Set the AimeDB server in Settings (host:port).',
      );
    }
    final key = utf8.encode(config.cardKey);
    if (key.length != 16) {
      throw const FormatException('Set a 16-byte AimeDB key in Settings.');
    }
    final chip = config.clientId.replaceAll(RegExp(r'[\s-]'), '');
    final game = config.powerOnGameId.trim();
    if (!RegExp(r'^[a-zA-Z0-9]{11,12}$').hasMatch(chip) ||
        !RegExp(r'^[a-zA-Z0-9]{4}$').hasMatch(game) ||
        config.placeId < 0 ||
        config.placeId > 0xffffffff) {
      throw const FormatException(
        'Check KeyChipID (11–12 characters), title_id and placeId in Settings.',
      );
    }
    final body = request.body;
    final length = _header + body.length;
    final packet = Uint8List((length + 15) & ~15);
    ByteData.sublistView(packet)
      ..setUint16(0, _magic, Endian.little)
      ..setUint16(2, 0x4023, Endian.little)
      ..setUint16(4, request.method.command, Endian.little)
      ..setUint16(6, length, Endian.little)
      ..setUint32(16, config.placeId, Endian.little);
    packet
      ..setAll(10, ascii.encode(game))
      ..setAll(20, ascii.encode(chip))
      ..setAll(_header, body);
    final aes = AESEngine()..init(true, KeyParameter(key));
    for (var i = 0; i < packet.length; i += 16) {
      aes.processBlock(packet, i, packet, i);
    }
    final socket = await Socket.connect(
      endpoint.host,
      endpoint.port,
      timeout: _timeout,
    );
    try {
      socket.add(packet);
      aes.init(false, KeyParameter(key));
      return await _read(socket, aes, request).timeout(_timeout);
    } finally {
      socket.destroy();
    }
  }

  Future<({int userId, String accessCode})> _read(
    Socket socket,
    AESEngine aes,
    CardRequest request,
  ) async {
    // TCP can split both the header and the encrypted blocks across reads.
    final bytes = Uint8List(65536);
    final fields = ByteData.sublistView(bytes);
    var received = 0;
    var decoded = 0;
    var length = _header;
    await for (final chunk in socket) {
      if (received + chunk.length > bytes.length) {
        throw AimeLoginException('AimeDB response too large');
      }
      bytes.setAll(received, chunk);
      received += chunk.length;
      while (decoded + 16 <= received && decoded < length) {
        aes.processBlock(bytes, decoded, bytes, decoded);
        decoded += 16;
        if (decoded == _header) {
          length = fields.getUint16(6, Endian.little);
          if (fields.getUint16(0, Endian.little) != _magic ||
              fields.getUint16(4, Endian.little) != request.method.reply) {
            throw AimeLoginException(
              'Unexpected AimeDB response. Check the server and key.',
            );
          }
          final status = fields.getUint16(8, Endian.little);
          if (status != 1)
            throw AimeLoginException(
              'AimeDB rejected the card (status $status).',
            );
          if (length < _header + (request.method == CardMethod.aime ? 22 : 4)) {
            throw AimeLoginException('Incomplete AimeDB account data');
          }
        }
      }
      if (decoded < length) continue;
      final id = fields.getUint32(_header, Endian.little);
      if (id == 0 || id == 0xffffffff)
        throw AimeLoginException('Card not registered');
      var code = request.data;
      if (request.method == CardMethod.aime) {
        code = bytes
            .sublist(_header + 12, _header + 22)
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        if (!RegExp(r'^[0-9]{20}$').hasMatch(code)) {
          throw AimeLoginException('Invalid access code returned by AimeDB');
        }
      }
      return (userId: id, accessCode: code);
    }
    throw AimeLoginException(
      'AimeDB closed the connection before sending a complete response.',
    );
  }
}
