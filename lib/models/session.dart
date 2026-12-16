import 'dart:convert';

/// Persisted login session. The cookie jar and timing survive an app restart so
/// the 60-second gate is still respected after the UI is reopened.
class UserSession {
  const UserSession({
    required this.userId,
    required this.accessCode,
    required this.loginId,
    required this.loginDateTime,
    required this.loginAtMs,
    required this.regionId,
    required this.placeId,
    required this.clientId,
    required this.token,
    required this.cookies,
    required this.fingerprint,
  });

  final int userId;
  final String accessCode;
  final int loginId;
  final int loginDateTime;
  final int loginAtMs;
  final int regionId;
  final int placeId;
  final String clientId;
  final String token;
  final Map<String, String> cookies;
  final String fingerprint;

  factory UserSession.fromJson(Map<String, dynamic> json) {
    final rawCookies = json['cookies'];
    return UserSession(
      userId: _int(json['userId']),
      accessCode: (json['accessCode'] ?? '').toString(),
      loginId: _int(json['loginId']),
      loginDateTime: _int(json['loginDateTime']),
      loginAtMs: _int(json['loginAtMs']),
      regionId: _int(json['regionId']),
      placeId: _int(json['placeId']),
      clientId: (json['clientId'] ?? '').toString(),
      token: (json['token'] ?? '').toString(),
      cookies: rawCookies is Map
          ? rawCookies.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            )
          : <String, String>{},
      fingerprint: (json['fingerprint'] ?? '').toString(),
    );
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('${value ?? 0}') ?? 0;
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'accessCode': accessCode,
    'loginId': loginId,
    'loginDateTime': loginDateTime,
    'loginAtMs': loginAtMs,
    'regionId': regionId,
    'placeId': placeId,
    'clientId': clientId,
    'token': token,
    'cookies': cookies,
    'fingerprint': fingerprint,
  };

  UserSession copyWith({
    int? userId,
    String? accessCode,
    int? loginId,
    int? loginDateTime,
    int? loginAtMs,
    int? regionId,
    int? placeId,
    String? clientId,
    String? token,
    Map<String, String>? cookies,
    String? fingerprint,
  }) {
    return UserSession(
      userId: userId ?? this.userId,
      accessCode: accessCode ?? this.accessCode,
      loginId: loginId ?? this.loginId,
      loginDateTime: loginDateTime ?? this.loginDateTime,
      loginAtMs: loginAtMs ?? this.loginAtMs,
      regionId: regionId ?? this.regionId,
      placeId: placeId ?? this.placeId,
      clientId: clientId ?? this.clientId,
      token: token ?? this.token,
      cookies: cookies ?? this.cookies,
      fingerprint: fingerprint ?? this.fingerprint,
    );
  }

  String toStorageJson() => jsonEncode(toJson());
}
