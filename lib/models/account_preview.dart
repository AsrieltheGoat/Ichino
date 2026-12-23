/// Player summary from `GetUserPreviewApi`.
///
/// Preview mode displays this summary without calling `UserLoginApi`,
/// so writes stay disabled and the 60-second cooldown never starts.
class AccountPreview {
  const AccountPreview({
    required this.userId,
    required this.userName,
    required this.isLogin,
    this.loginId = 0,
    this.lastGameId = '',
    this.lastRomVersion = '',
    this.lastDataVersion = '',
    this.lastLoginDate = '',
    this.lastPlayDate = '',
    this.playerRating = 0,
    this.nameplateId = 0,
    this.iconId = 0,
    this.trophyId = 0,
    this.isNetMember = false,
    this.isInherit = false,
    this.totalAwake = 0,
    this.dispRate = 0,
    this.dailyBonusDate = '',
    this.headPhoneVolume = 0,
    this.banState = 0,
    this.errorId = 0,
  });

  final int userId;
  final String userName;
  final bool isLogin;
  final int loginId;
  final String lastGameId;
  final String lastRomVersion;
  final String lastDataVersion;
  final String lastLoginDate;
  final String lastPlayDate;
  final int playerRating;
  final int nameplateId;
  final int iconId;
  final int trophyId;
  final bool isNetMember;
  final bool isInherit;
  final int totalAwake;
  final int dispRate;
  final String dailyBonusDate;
  final int headPhoneVolume;
  final int banState;
  final int errorId;

  String get displayName => userName.trim().isEmpty ? 'Unnamed player' : userName;

  factory AccountPreview.fromJson(Map<String, dynamic> json) {
    return AccountPreview(
      userId: _int(json['userId']),
      userName: _string(json['userName']),
      isLogin: _bool(json['isLogin']),
      loginId: _int(json['loginId']),
      lastGameId: _string(json['lastGameId']),
      lastRomVersion: _string(json['lastRomVersion']),
      lastDataVersion: _string(json['lastDataVersion']),
      lastLoginDate: _string(json['lastLoginDate']),
      lastPlayDate: _string(json['lastPlayDate']),
      playerRating: _int(json['playerRating']),
      nameplateId: _int(json['nameplateId']),
      iconId: _int(json['iconId']),
      trophyId: _int(json['trophyId']),
      isNetMember: _bool(json['isNetMember']),
      isInherit: _bool(json['isInherit']),
      totalAwake: _int(json['totalAwake']),
      dispRate: _int(json['dispRate']),
      dailyBonusDate: _string(json['dailyBonusDate']),
      headPhoneVolume: _int(json['headPhoneVolume']),
      banState: _int(json['banState']),
      errorId: _int(json['errorId']),
    );
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static String _string(Object? value) => value == null ? '' : value.toString();

  static bool _bool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }
}
