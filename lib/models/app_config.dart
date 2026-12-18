import 'dart:convert';

/// Default protocol constants extracted from the Chinese maimai DX ingenuity
/// client (Assembly-CSharp.unpack.dll, 1.60).
class IchinoDefaults {
  static const String serverBaseUrl = 'http://127.0.0.1:8080/Maimai2Servlet/';
  static const String aesKey = '6uI>682:zU^q>I8e@3XwAUDxr:16[LE<';
  static const String aesIv = 'TdSl4FDf:6BPVG@5';
  static const String obfuscateParam = 'E1eB3DfD';
  static const String httpHeaderEncryption = '1.60';
  static const String apiSuffix = 'MaimaiChn';

  static const String powerOnSerial = 'A63E01A000000001';
  static const String clientId = 'A63E01A000000001';

  static const String chimeEndpoint =
      'http://127.0.0.1:8080/wc_aime/api/get_data';

  static const int loginCooldownSeconds = 60;
  static const int logoutDelaySeconds = 2;
  static const int int32Min = -2147483648;
  static const int int32Max = 2147483647;
}

/// User-editable configuration. Everything required by the protocol can be
/// customised, including the legacy AES key/IV and endpoint suffix salt.
class AppConfig {
  const AppConfig({
    this.serverBaseUrl = '',
    this.aesKey = '',
    this.aesIv = '',
    this.obfuscateParam = '',
    this.httpHeaderEncryption = '',
    this.userId = 0,
    this.accessCode = '',
    this.clientId = '',
    this.regionId = 0,
    this.regionName = '',
    this.placeId = 0,
    this.placeName = '',
    this.token = '',
    this.usePowerOn = false,
    this.powerOnUrl = '',
    this.powerOnGameId = 'SDGB',
    this.powerOnVersion = '1.60',
    this.powerOnSerial = '',
    this.powerOnKeyChipId = '',
    this.powerOnFormatVersion = 3,
    this.powerOnFirmVersion = '',
    this.powerOnBootVersion = '',
    this.powerOnIp = '',
    this.chimeEndpoint = '',
    this.chimeSalt = '',
    this.themeMode = 'system',
    this.themeColor = defaultThemeColor,
    this.uiStyle = defaultUiStyle,
  });

  static const String defaultThemeColor = '#1F4BFF';
  static const String systemThemeColor = 'system';
  static const String defaultUiStyle = 'material';

  final String serverBaseUrl;
  final String aesKey;
  final String aesIv;
  final String obfuscateParam;
  final String httpHeaderEncryption;

  final int userId;
  final String accessCode;
  final String clientId;
  final int regionId;
  final String regionName;
  final int placeId;
  final String placeName;
  final String token;

  /// 固定为 false，不随配置或界面更改。
  bool get isContinue => false;

  /// 固定为 0，不随配置或界面更改。
  int get genericFlag => 0;

  final bool usePowerOn;
  final String powerOnUrl;
  final String powerOnGameId;
  final String powerOnVersion;
  final String powerOnSerial;
  final String powerOnKeyChipId;
  final int powerOnFormatVersion;
  final String powerOnFirmVersion;
  final String powerOnBootVersion;
  final String powerOnIp;

  final String chimeEndpoint;
  final String chimeSalt;

  /// system / light / dark
  final String themeMode;

  /// 主题种子色，6 位十六进制 RGB，例如 `#1F4BFF`。
  final String themeColor;

  /// 界面风格：material / miuix。
  final String uiStyle;

  static String normalizeUiStyle(
    String raw, {
    String fallback = defaultUiStyle,
  }) {
    final value = raw.trim().toLowerCase();
    return value == 'material' || value == 'miuix' ? value : fallback;
  }

  static String normalizeThemeColor(
    String raw, {
    String fallback = defaultThemeColor,
  }) {
    var value = raw.trim();
    if (value.toLowerCase() == systemThemeColor) return systemThemeColor;
    if (value.startsWith('#')) value = value.substring(1);
    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) {
      return '#${value.toUpperCase()}';
    }
    return fallback;
  }

  static int _asInt(Object? value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static bool _asBool(Object? value, bool fallback) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.toLowerCase();
      if (lower == 'true' || lower == '1') return true;
      if (lower == 'false' || lower == '0') return false;
    }
    return fallback;
  }

  static String _asString(Object? value, String fallback) {
    if (value == null) return fallback;
    return value.toString();
  }

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    const d = AppConfig();
    final rawClientId = _asString(json['clientId'], d.clientId).trim();
    final rawKeyChipId = _asString(
      json['powerOnKeyChipId'],
      d.powerOnKeyChipId,
    ).trim();
    final sharedClientId = rawKeyChipId.isNotEmpty ? rawKeyChipId : rawClientId;
    return AppConfig(
      serverBaseUrl: _asString(json['serverBaseUrl'], d.serverBaseUrl),
      aesKey: _asString(json['aesKey'], d.aesKey),
      aesIv: _asString(json['aesIv'], d.aesIv),
      obfuscateParam: _asString(json['obfuscateParam'], d.obfuscateParam),
      httpHeaderEncryption: _asString(
        json['httpHeaderEncryption'],
        d.httpHeaderEncryption,
      ),
      userId: _asInt(json['userId'], d.userId),
      accessCode: _asString(json['accessCode'], d.accessCode),
      clientId: sharedClientId,
      regionId: _asInt(json['regionId'], d.regionId),
      regionName: _asString(json['regionName'], d.regionName),
      placeId: _asInt(json['placeId'], d.placeId),
      placeName: _asString(json['placeName'], d.placeName),
      token: _asString(json['token'], d.token),
      usePowerOn: _asBool(json['usePowerOn'], d.usePowerOn),
      powerOnUrl: _asString(json['powerOnUrl'], d.powerOnUrl),
      powerOnGameId: _asString(json['powerOnGameId'], d.powerOnGameId),
      powerOnVersion: () {
        final value = _asString(json['powerOnVersion'], d.powerOnVersion);
        return value == '1.60.00' ? '1.60' : value;
      }(),
      powerOnSerial: _asString(json['powerOnSerial'], d.powerOnSerial),
      powerOnKeyChipId: sharedClientId,
      powerOnFormatVersion: _asInt(
        json['powerOnFormatVersion'],
        d.powerOnFormatVersion,
      ),
      powerOnFirmVersion: _asString(
        json['powerOnFirmVersion'],
        d.powerOnFirmVersion,
      ),
      powerOnBootVersion: _asString(
        json['powerOnBootVersion'],
        d.powerOnBootVersion,
      ),
      powerOnIp: _asString(json['powerOnIp'], d.powerOnIp),
      chimeEndpoint: _asString(json['chimeEndpoint'], d.chimeEndpoint),
      chimeSalt: _asString(json['chimeSalt'], d.chimeSalt),
      themeMode: _asString(json['themeMode'], d.themeMode),
      themeColor: normalizeThemeColor(
        _asString(json['themeColor'], d.themeColor),
        fallback: d.themeColor,
      ),
      uiStyle: normalizeUiStyle(_asString(json['uiStyle'], d.uiStyle)),
    );
  }

  static const String legacyStorageKey = 'title_server_config';

  factory AppConfig.fromLegacyJson(Map<String, dynamic> json) {
    final rawKeychip = _asString(json['keychipId'], '').trim();
    var clientId = _asString(json['clientId'], '').trim();
    if (clientId.isEmpty) {
      final cleaned = rawKeychip
          .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
          .toUpperCase();
      if (cleaned.length >= 11) clientId = cleaned.substring(0, 11);
    }
    final apiVersion = _asString(json['apiVersion'], '').trim();
    final headerEncryption = _asString(json['httpHeaderEncryption'], '').trim();
    final aimeUrl = _asString(json['aimeUrl'], '').trim();
    final chimeEndpoint = _asString(json['chimeEndpoint'], '').trim();
    final aimeSalt = _asString(json['aimeSalt'], '').trim();
    final chimeSalt = _asString(json['chimeSalt'], '').trim();
    const defaults = AppConfig();
    final rawPowerOnVersion = _asString(
      json['powerOnVersion'],
      defaults.powerOnVersion,
    );
    final powerOnVersion = rawPowerOnVersion == '1.60.00'
        ? '1.60'
        : rawPowerOnVersion;
    final rawPowerOnKeyChipId = _asString(json['powerOnKeyChipId'], '').trim();
    final sharedClientId = rawPowerOnKeyChipId.isNotEmpty
        ? rawPowerOnKeyChipId
        : clientId;
    return AppConfig(
      serverBaseUrl: _asString(json['titleServerUrl'], '').trim(),
      aesKey: _asString(json['aesKey'], ''),
      aesIv: _asString(json['aesIv'], ''),
      obfuscateParam: _asString(json['obfuscateParam'], '').trim(),
      httpHeaderEncryption: apiVersion.isNotEmpty
          ? apiVersion
          : headerEncryption,
      clientId: sharedClientId,
      regionId: _asInt(json['regionId'], 0),
      regionName: _asString(json['regionName'], '').trim(),
      placeId: _asInt(json['placeId'], 0),
      placeName: _asString(json['placeName'], '').trim(),
      chimeEndpoint: aimeUrl.isNotEmpty ? aimeUrl : chimeEndpoint,
      chimeSalt: aimeSalt.isNotEmpty ? aimeSalt : chimeSalt,
      powerOnUrl: _asString(json['powerOnUrl'], defaults.powerOnUrl),
      powerOnGameId: _asString(json['powerOnGameId'], defaults.powerOnGameId),
      powerOnVersion: powerOnVersion,
      powerOnSerial: _asString(json['powerOnSerial'], defaults.powerOnSerial),
      powerOnKeyChipId: sharedClientId,
      powerOnFormatVersion: _asInt(
        json['powerOnFormatVersion'],
        defaults.powerOnFormatVersion,
      ),
      powerOnFirmVersion: _asString(
        json['powerOnFirmVersion'],
        defaults.powerOnFirmVersion,
      ),
      powerOnBootVersion: _asString(
        json['powerOnBootVersion'],
        defaults.powerOnBootVersion,
      ),
      powerOnIp: _asString(json['powerOnIp'], defaults.powerOnIp),
    );
  }

  /// Accepts a 2.0 config JSON, a 1.0 config JSON, or the base64(JSON) text
  /// copied by 1.0's export button.
  static AppConfig parseCompatibleText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('配置内容为空');
    }
    String jsonText;
    if (trimmed.startsWith('{')) {
      jsonText = trimmed;
    } else {
      final compact = trimmed.replaceAll(RegExp(r'\s+'), '');
      try {
        jsonText = utf8.decode(base64Decode(compact));
      } on FormatException {
        throw const FormatException('配置不是有效的 JSON 或 Base64');
      }
    }
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('配置格式无效');
    }
    final map = decoded.cast<String, dynamic>();
    if (map.containsKey('titleServerUrl') ||
        map.containsKey('apiVersion') ||
        map.containsKey('keychipId')) {
      return AppConfig.fromLegacyJson(map);
    }
    return AppConfig.fromJson(map);
  }

  bool get hasConnectionInfo =>
      serverBaseUrl.trim().isNotEmpty ||
      aesKey.isNotEmpty ||
      aesIv.isNotEmpty ||
      clientId.trim().isNotEmpty ||
      chimeEndpoint.trim().isNotEmpty ||
      powerOnUrl.trim().isNotEmpty ||
      powerOnKeyChipId.trim().isNotEmpty ||
      powerOnSerial.trim().isNotEmpty ||
      powerOnFirmVersion.trim().isNotEmpty ||
      powerOnBootVersion.trim().isNotEmpty ||
      powerOnIp.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'serverBaseUrl': serverBaseUrl,
    'aesKey': aesKey,
    'aesIv': aesIv,
    'obfuscateParam': obfuscateParam,
    'httpHeaderEncryption': httpHeaderEncryption,
    'userId': userId,
    'accessCode': accessCode,
    'clientId': clientId,
    'regionId': regionId,
    'regionName': regionName,
    'placeId': placeId,
    'placeName': placeName,
    'token': token,
    'isContinue': false,
    'genericFlag': 0,
    'usePowerOn': usePowerOn,
    'powerOnUrl': powerOnUrl,
    'powerOnGameId': powerOnGameId,
    'powerOnVersion': powerOnVersion,
    'powerOnSerial': powerOnSerial,
    'powerOnKeyChipId': powerOnKeyChipId,
    'powerOnFormatVersion': powerOnFormatVersion,
    'powerOnFirmVersion': powerOnFirmVersion,
    'powerOnBootVersion': powerOnBootVersion,
    'powerOnIp': powerOnIp,
    'chimeEndpoint': chimeEndpoint,
    'chimeSalt': chimeSalt,
    'themeMode': themeMode,
    'themeColor': themeColor,
    'uiStyle': uiStyle,
  };

  Map<String, dynamic> toLegacyJson() => <String, dynamic>{
    'titleServerUrl': serverBaseUrl,
    'aesKey': aesKey,
    'aesIv': aesIv,
    'obfuscateParam': obfuscateParam,
    'apiVersion': httpHeaderEncryption,
    'clientId': clientId,
    'regionId': regionId,
    'placeId': placeId,
    'regionName': regionName,
    'placeName': placeName,
    'keychipId': clientId,
    'aimeUrl': chimeEndpoint,
    'aimeSalt': chimeSalt,
    'powerOnUrl': powerOnUrl,
    'powerOnGameId': powerOnGameId,
    'powerOnVersion': powerOnVersion,
    'powerOnSerial': powerOnSerial,
    'powerOnKeyChipId': powerOnKeyChipId,
    'powerOnFormatVersion': powerOnFormatVersion,
    'powerOnFirmVersion': powerOnFirmVersion,
    'powerOnBootVersion': powerOnBootVersion,
    'powerOnIp': powerOnIp,
  };

  String toLegacyBase64() =>
      base64Encode(utf8.encode(jsonEncode(toLegacyJson())));

  AppConfig copyWith({
    String? serverBaseUrl,
    String? aesKey,
    String? aesIv,
    String? obfuscateParam,
    String? httpHeaderEncryption,
    int? userId,
    String? accessCode,
    String? clientId,
    int? regionId,
    String? regionName,
    int? placeId,
    String? placeName,
    String? token,
    bool? usePowerOn,
    String? powerOnUrl,
    String? powerOnGameId,
    String? powerOnVersion,
    String? powerOnSerial,
    String? powerOnKeyChipId,
    int? powerOnFormatVersion,
    String? powerOnFirmVersion,
    String? powerOnBootVersion,
    String? powerOnIp,
    String? chimeEndpoint,
    String? chimeSalt,
    String? themeMode,
    String? themeColor,
    String? uiStyle,
  }) {
    final nextClientId =
        powerOnKeyChipId ??
        clientId ??
        (this.powerOnKeyChipId.trim().isNotEmpty
            ? this.powerOnKeyChipId
            : this.clientId);
    return AppConfig(
      serverBaseUrl: serverBaseUrl ?? this.serverBaseUrl,
      aesKey: aesKey ?? this.aesKey,
      aesIv: aesIv ?? this.aesIv,
      obfuscateParam: obfuscateParam ?? this.obfuscateParam,
      httpHeaderEncryption: httpHeaderEncryption ?? this.httpHeaderEncryption,
      userId: userId ?? this.userId,
      accessCode: accessCode ?? this.accessCode,
      clientId: nextClientId,
      regionId: regionId ?? this.regionId,
      regionName: regionName ?? this.regionName,
      placeId: placeId ?? this.placeId,
      placeName: placeName ?? this.placeName,
      token: token ?? this.token,
      usePowerOn: usePowerOn ?? this.usePowerOn,
      powerOnUrl: powerOnUrl ?? this.powerOnUrl,
      powerOnGameId: powerOnGameId ?? this.powerOnGameId,
      powerOnVersion: powerOnVersion ?? this.powerOnVersion,
      powerOnSerial: powerOnSerial ?? this.powerOnSerial,
      powerOnKeyChipId: nextClientId,
      powerOnFormatVersion: powerOnFormatVersion ?? this.powerOnFormatVersion,
      powerOnFirmVersion: powerOnFirmVersion ?? this.powerOnFirmVersion,
      powerOnBootVersion: powerOnBootVersion ?? this.powerOnBootVersion,
      powerOnIp: powerOnIp ?? this.powerOnIp,
      chimeEndpoint: chimeEndpoint ?? this.chimeEndpoint,
      chimeSalt: chimeSalt ?? this.chimeSalt,
      themeMode: themeMode ?? this.themeMode,
      themeColor: themeColor ?? this.themeColor,
      uiStyle: uiStyle ?? this.uiStyle,
    );
  }

  String get normalizedServerBaseUrl {
    var value = serverBaseUrl.trim();
    if (value.isEmpty) return value;
    if (!value.endsWith('/')) value = '$value/';
    return value;
  }

  bool get hasAccount => userId > 0 && accessCode.trim().isNotEmpty;

  /// 扫码登录签的是**完整 Keychip**（例如 `A63E-01C30471007`），游戏服务器那边
  /// 才用 11 位短码。按 Ichino-master 的约定：前 4 位 + 连字符 + 余下 + placeId。
  /// 只填了 11 位短码也能还原；不足 11 位视为未配置。
  String get fullKeychipId {
    final raw = clientId.replaceAll(RegExp(r'[\s\-]'), '').toUpperCase();
    if (raw.length < 11) return '';
    final short = '${raw.substring(0, 4)}-${raw.substring(4)}';
    return raw.length == 11 ? '$short$placeId' : short;
  }

  String get sessionFingerprint => [
    normalizedServerBaseUrl,
    userId.toString(),
    accessCode.trim(),
    clientId.trim(),
    aesKey,
    aesIv,
    obfuscateParam,
    httpHeaderEncryption,
    regionId.toString(),
    placeId.toString(),
  ].join('\u001f');

  static bool isValidHttpUrl(String raw) {
    final uri = Uri.tryParse(raw.trim());
    return uri != null &&
        uri.hasScheme &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  List<String> connectionErrors({bool requireAccount = true}) {
    final errors = <String>[];
    if (!isValidHttpUrl(serverBaseUrl)) {
      errors.add('服务器端点需要是有效的 http/https 地址');
    }
    final keyBytes = utf8.encode(aesKey).length;
    if (keyBytes != 32) {
      errors.add('AES Key 按 UTF-8 编码后需为 32 字节（当前 $keyBytes）');
    }
    final ivBytes = utf8.encode(aesIv).length;
    if (ivBytes != 16) {
      errors.add('AES IV 按 UTF-8 编码后需为 16 字节（当前 $ivBytes）');
    }
    if (obfuscateParam.isEmpty) {
      errors.add('ObfuscateParam 需填写');
    }
    if (httpHeaderEncryption.isEmpty) {
      errors.add('DefaultHttpHeaderEncryption 需填写');
    }
    if (requireAccount && !hasAccount) {
      errors.add('请填写 userId 与 accessCode');
    }
    if (clientId.trim().isEmpty) {
      errors.add('clientId（Keychip 短码）需填写');
    }
    if (themeMode != 'system' && themeMode != 'light' && themeMode != 'dark') {
      errors.add('主题模式无效');
    }
    return errors;
  }

  /// 扫码登录只依赖连接参数与 Keychip，不需要预先填写 userId/accessCode。
  List<String> qrConnectionErrors() {
    final errors = connectionErrors(requireAccount: false);
    if (clientId.trim().isNotEmpty && fullKeychipId.isEmpty) {
      errors.add('clientId（Keychip 短码）至少 11 位，才能用于扫码登录');
    }
    return errors;
  }
}
