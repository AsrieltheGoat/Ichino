import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/account_preview.dart';
import '../models/account_snapshot.dart';
import '../models/app_config.dart';
import '../models/log_entry.dart';
import '../models/mapping.dart';
import '../models/mutation_engine.dart';
import '../models/session.dart';
import '../services/aime_login_client.dart';
import '../services/card_login_client.dart';
import '../services/chime_client.dart';
import '../services/game_client.dart';
import '../services/mai_repository.dart';
import '../services/mapping_repository.dart';
import '../services/opt_delivery_client.dart';
import '../services/opt_mapping_extractor.dart';
import '../services/opt_service.dart';
import '../services/opt_unpacker.dart';
import '../services/poweron_client.dart';
import '../services/song_alias_service.dart';
import '../services/song_query_service.dart';
import '../services/user_all_payload_builder.dart';

class WriteResult {
  const WriteResult._(this.ok, this.message, {this.blockedByTickets = false});

  factory WriteResult.success([String message = 'Sent']) =>
      WriteResult._(true, message);

  factory WriteResult.failure(
    String message, {
    bool blockedByTickets = false,
  }) => WriteResult._(false, message, blockedByTickets: blockedByTickets);

  final bool ok;
  final String message;
  final bool blockedByTickets;
}

typedef UserAllMutator = String? Function(Map<String, dynamic> userAll);

String formatCountdown(Duration duration) {
  final seconds = duration.inMilliseconds <= 0
      ? 0
      : (duration.inMilliseconds / 1000).ceil();
  final minutesPart = (seconds ~/ 60).toString().padLeft(2, '0');
  final secondsPart = (seconds % 60).toString().padLeft(2, '0');
  return '$minutesPart:$secondsPart';
}

class AppController extends ChangeNotifier {
  AppController({
    GameClient? gameClient,
    AimeLoginClient? aimeClient,
    CardLoginClient? cardClient,
    PowerOnClient? powerOnClient,
    ChimeClient? chimeClient,
    MaiRepository? repository,
    MappingRepository? mappingRepository,
    OptService? optService,
    OptDeliveryClient? optDeliveryClient,
    SongAliasService? songAliasService,
    SongQueryService? songQueryService,
    A000Mapping? mappingOverride,
  }) : _mapping = mappingOverride {
    this.gameClient = gameClient ?? GameClient();
    this.aimeClient = aimeClient ?? AimeLoginClient();
    this.cardClient = cardClient ?? CardLoginClient();
    this.powerOnClient = powerOnClient ?? PowerOnClient();
    this.chimeClient = chimeClient ?? ChimeClient();
    this.mappingRepository = mappingRepository ?? MappingRepository();
    this.optService = optService ?? OptService();
    this.optDeliveryClient = optDeliveryClient ?? OptDeliveryClient();
    this.songAliasService = songAliasService ?? SongAliasService();
    this.songQueryService = songQueryService ?? SongQueryService();
    this.repository = repository ?? MaiRepository(this.gameClient);
  }

  static const String _configKey = 'ichino.config.v2';
  static const String _sessionKey = 'ichino.session.v2';
  static const String _songAliasKey = 'ichino.songAliases.v1';

  late final GameClient gameClient;
  late final AimeLoginClient aimeClient;
  late final CardLoginClient cardClient;
  late final PowerOnClient powerOnClient;
  late final ChimeClient chimeClient;
  late final MaiRepository repository;
  late final MappingRepository mappingRepository;
  late final OptService optService;
  late final OptDeliveryClient optDeliveryClient;
  late final SongAliasService songAliasService;
  late final SongQueryService songQueryService;

  AppConfig _config = const AppConfig();
  A000Mapping? _mapping;
  UserSession? _session;
  AccountPreview? _preview;
  AccountSnapshot? _snapshot;
  SharedPreferences? _prefs;
  Timer? _ticker;
  DateTime _now = DateTime.now();
  final ValueNotifier<DateTime> _clock = ValueNotifier<DateTime>(
    DateTime.now(),
  );
  ValueListenable<DateTime> get clock => _clock;
  bool _initialized = false;
  bool _busyLogin = false;
  bool _busyLogout = false;
  bool _busyRefresh = false;
  bool _busyWrite = false;
  bool _busyPowerOn = false;
  bool _busyChime = false;
  bool _busyOpt = false;
  String? _busyLabel;
  final List<LogEntry> _logs = <LogEntry>[];
  ChimeLookupResult? _lastChime;
  OptOperationResult? _lastOpt;
  String _optPhase = '';
  int _optCurrent = 0;
  int? _optTotal;

  final Map<int, List<String>> _songAliases = <int, List<String>>{};
  bool _busySongAliases = false;
  bool _songAliasRefreshAttempted = false;
  bool _disposed = false;

  AppConfig get config => _config;
  Map<int, List<String>> get songAliases =>
      Map<int, List<String>>.unmodifiable(_songAliases);
  bool get busySongAliases => _busySongAliases;
  A000Mapping? get mapping => _mapping;
  UserSession? get session => _session;
  AccountPreview? get preview => _preview;
  AccountSnapshot? get snapshot => _snapshot;
  bool get initialized => _initialized;
  bool get isLoggedIn => _session != null;

  /// Preview mode retrieves the summary via aimedb and `GetUserPreviewApi` without calling
  /// `UserLoginApi`. Account sync and writes remain disabled.
  bool get isPreviewOnly => _session == null && _preview != null;
  bool get hasPreview => _preview != null;
  bool get busyLogin => _busyLogin;
  bool get busyLogout => _busyLogout;
  bool get busyRefresh => _busyRefresh;
  bool get busyWrite => _busyWrite;
  bool get busyPowerOn => _busyPowerOn;
  bool get busyChime => _busyChime;
  bool get busyOpt => _busyOpt;
  String? get busyLabel => _busyLabel;
  bool get isBusy =>
      _busyLogin ||
      _busyLogout ||
      _busyRefresh ||
      _busyWrite ||
      _busyPowerOn ||
      _busyChime ||
      _busyOpt;
  DateTime get now => _now;
  List<LogEntry> get logs => List<LogEntry>.unmodifiable(_logs);
  ChimeLookupResult? get lastChime => _lastChime;
  OptOperationResult? get lastOpt => _lastOpt;
  String get optPhase => _optPhase;
  int get optCurrent => _optCurrent;
  int? get optTotal => _optTotal;
  double? get optFraction =>
      (_optTotal != null && _optTotal! > 0) ? _optCurrent / _optTotal! : null;

  Duration get cooldownRemaining {
    final active = _session;
    if (active == null) return Duration.zero;
    final endMs = active.loginAtMs + IchinoDefaults.loginCooldownSeconds * 1000;
    final remaining = endMs - _now.millisecondsSinceEpoch;
    return remaining > 0 ? Duration(milliseconds: remaining) : Duration.zero;
  }

  bool get inCooldown => cooldownRemaining > Duration.zero;
  int get cooldownSecondsLeft => cooldownRemaining.inMilliseconds <= 0
      ? 0
      : (cooldownRemaining.inMilliseconds / 1000).ceil();
  bool get ticketBlocked => _snapshot?.hasBlockingTickets ?? false;

  Future<void> init() async {
    if (_initialized) return;
    _prefs = await SharedPreferences.getInstance();
    final rawConfig = _prefs!.getString(_configKey);
    var configLoaded = false;
    if (rawConfig != null && rawConfig.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawConfig);
        if (decoded is Map) {
          _config = AppConfig.fromJson(decoded.cast<String, dynamic>());
          configLoaded = true;
        }
      } on Object catch (error) {
        addLog(LogLevel.error, 'Could not read settings', '$error');
      }
    }
    if (!configLoaded) {
      final legacyRaw = _prefs!.getString(AppConfig.legacyStorageKey);
      if (legacyRaw != null && legacyRaw.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(legacyRaw);
          if (decoded is Map) {
            final migrated = AppConfig.fromLegacyJson(
              decoded.cast<String, dynamic>(),
            );
            if (migrated.hasConnectionInfo) {
              _config = migrated;
              await _prefs!.setString(
                _configKey,
                jsonEncode(migrated.toJson()),
              );
              addLog(
                LogLevel.info,
                'Legacy settings migrated',
                'Server, encryption, region and Chime settings migrated. Re-enter account details.',
              );
            }
          }
        } on Object catch (error) {
          addLog(LogLevel.error, 'Could not migrate legacy settings', '$error');
        }
      }
    }
    if (_mapping == null) {
      try {
        _mapping = await mappingRepository.loadActive();
      } on Object catch (error) {
        addLog(LogLevel.error, 'Could not read mapping', '$error');
      }
    }
    final rawSession = _prefs!.getString(_sessionKey);
    if (rawSession != null && rawSession.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawSession);
        if (decoded is Map) {
          final restored = UserSession.fromJson(
            decoded.cast<String, dynamic>(),
          );
          if (restored.userId == _config.userId &&
              restored.fingerprint == _config.sessionFingerprint) {
            _session = restored;
            gameClient.jar.replaceAll(restored.cookies);
          } else {
            await _prefs!.remove(_sessionKey);
          }
        }
      } on Object catch (error) {
        addLog(LogLevel.error, 'Could not restore session', '$error');
      }
    }
    final cachedAliases = _prefs!.getString(_songAliasKey);
    if (cachedAliases != null && cachedAliases.isNotEmpty) {
      try {
        _songAliases.addAll(SongAliasService.decodeCache(cachedAliases));
      } on Object catch (error) {
        addLog(LogLevel.warning, 'Could not read song alias cache', '$error');
      }
    }
    _now = DateTime.now();
    _initialized = true;
    notifyListeners();
    // Sync restored sessions immediately. The login cooldown does not affect Get requests.
    if (_session != null) {
      unawaited(_fetchSnapshot(_session!));
    }
    unawaited(refreshSongAliases(silent: true));
  }

  Future<void> refreshSongAliases({
    bool silent = false,
    bool force = false,
  }) async {
    if (_busySongAliases ||
        _disposed ||
        (_songAliasRefreshAttempted && !force)) {
      return;
    }
    _songAliasRefreshAttempted = true;
    _busySongAliases = true;
    if (!silent) notifyListeners();
    try {
      final aliases = await songAliasService.fetch();
      if (_disposed) return;
      if (aliases.isNotEmpty) {
        _songAliases
          ..clear()
          ..addAll(aliases);
        await _prefs?.setString(
          _songAliasKey,
          SongAliasService.encodeCache(aliases),
        );
      }
      if (!silent) {
        addLog(LogLevel.success, 'Song aliases updated', 'Songs with aliases: ${aliases.length}');
      }
    } on Object catch (error) {
      if (!silent && !_disposed) {
        addLog(LogLevel.error, 'Could not load song aliases', '$error');
      }
    } finally {
      _busySongAliases = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    _syncCooldownTicker();
    super.notifyListeners();
  }

  /// Run the timer only during the 60-second login cooldown
  /// to avoid periodic rebuilds while idle.
  void _syncCooldownTicker() {
    if (_disposed) return;
    final shouldTick = _session != null && inCooldown;
    if (shouldTick) {
      _ticker ??= Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => _onTick(),
      );
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
    _clock.dispose();
    super.dispose();
  }

  void _onTick() {
    if (_disposed) return;
    _now = DateTime.now();
    final cooling = _session != null && inCooldown;
    // Only clock subscribers (overview countdown, warning banner and sidebar status)
    // need to rebuild each second. Leave the rest of the page and shell alone.
    _clock.value = _now;

    if (!cooling) {
      notifyListeners();
    }
  }

  Future<void> _persistConfig() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(_configKey, jsonEncode(_config.toJson()));
  }

  Future<void> _persistSession() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final active = _session;
    if (active == null) {
      await prefs.remove(_sessionKey);
    } else {
      await prefs.setString(_sessionKey, active.toStorageJson());
    }
  }

  void addLog(LogLevel level, String title, [String message = '']) {
    _logs.insert(
      0,
      LogEntry(
        time: DateTime.now(),
        level: level,
        title: title,
        message: message,
      ),
    );
    if (_logs.length > 240) _logs.removeRange(240, _logs.length);
    final tag = level.name.toUpperCase();
    debugPrint('[$tag] $title${message.isEmpty ? '' : ' · $message'}');
  }

  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }

  Future<void> updateConfig(AppConfig next) async {
    final previous = _config;
    _config = next;
    final active = _session;
    if (active != null && next.sessionFingerprint != active.fingerprint) {
      _session = null;
      _snapshot = null;
      gameClient.jar.clear();
      final prefs = _prefs;
      if (prefs != null) await prefs.remove(_sessionKey);
      addLog(LogLevel.warning, 'Connection settings changed', 'Local session expired. Log in again with the new server or account settings.');
    }
    if (_preview != null &&
        (next.sessionFingerprint != previous.sessionFingerprint ||
            next.token != previous.token)) {
      _preview = null;
      addLog(LogLevel.warning, 'Connection settings changed', 'Preview expired. Log in again.');
    }
    await _persistConfig();
    notifyListeners();
  }

  Future<bool> importConfigText(String raw) async {
    try {
      final imported = AppConfig.parseCompatibleText(raw);
      if (!imported.hasConnectionInfo) {
        addLog(LogLevel.warning, 'Settings import failed', 'No connection details in these settings');
        notifyListeners();
        return false;
      }
      var merged = imported;
      if (merged.userId == 0 && merged.accessCode.isEmpty) {
        merged = merged.copyWith(
          userId: _config.userId,
          accessCode: _config.accessCode,
        );
      }
      merged = merged.copyWith(
        themeMode: _config.themeMode,
        themeColor: _config.themeColor,
        uiStyle: _config.uiStyle,
      );
      await updateConfig(merged);
      addLog(LogLevel.success, 'Settings imported', 'Imported compatible settings');
      return true;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Settings import failed', '$error');
      notifyListeners();
      return false;
    }
  }

  Future<void> setThemeMode(String mode) async {
    if (_config.themeMode == mode) return;
    await updateConfig(_config.copyWith(themeMode: mode));
  }

  Future<void> setThemeColor(String color) async {
    final normalized = AppConfig.normalizeThemeColor(
      color,
      fallback: _config.themeColor,
    );
    if (_config.themeColor == normalized) return;
    await updateConfig(_config.copyWith(themeColor: normalized));
  }

  Future<void> setUiStyle(String style) async {
    final normalized = AppConfig.normalizeUiStyle(
      style,
      fallback: _config.uiStyle,
    );
    if (_config.uiStyle == normalized) return;
    await updateConfig(_config.copyWith(uiStyle: normalized));
  }

  String? writeBlockedReason({bool allowTicketDestroy = false}) {
    if (_busyLogout) return 'Logging out. Please wait.';
    if (_preview != null && _session == null) {
      return 'Preview mode only shows a summary. Log in to the game server first.';
    }
    final active = _session;
    if (active == null) return 'Log in from Overview first';
    if (_busyLogin) return 'Login in progress';
    if (inCooldown) {
      return 'Wait 60 seconds after login. Remaining: ${formatCountdown(cooldownRemaining)}';
    }
    if (_busyRefresh) return 'Syncing account data';
    if (_busyWrite) return _busyLabel ?? 'Write in progress';
    final current = _snapshot;
    if (current == null) return 'Account data is out of sync. Refresh first.';
    if (!allowTicketDestroy && current.hasBlockingTickets) {
      return 'Writes paused because you have unused regular tickets';
    }
    return null;
  }

  AppConfig _configWithPowerOn(AppConfig base, PowerOnResult result) {
    // Keep the existing server endpoint when applying other PowerOn settings.
    return base.copyWith(
      regionId: result.regionId,
      regionName: result.regionName.isEmpty
          ? base.regionName
          : result.regionName,
      placeId: result.placeId,
      placeName: result.placeName.isEmpty ? base.placeName : result.placeName,
      clientId: result.clientId.isNotEmpty ? result.clientId : base.clientId,
      token: result.token.isNotEmpty ? result.token : base.token,
    );
  }

  Future<bool> login() async {
    if (_busyLogin || _busyLogout || _busyPowerOn) return false;
    if (_session != null) {
      addLog(LogLevel.warning, 'Login skipped', 'A session is already active. Refresh account data instead.');
      notifyListeners();
      return false;
    }
    final errors = _config.connectionErrors();
    if (errors.isNotEmpty) {
      addLog(LogLevel.error, 'Pre-login check failed', errors.join('; '));
      notifyListeners();
      return false;
    }
    _busyLogin = true;
    _busyLabel = 'Preparing to log in…';
    notifyListeners();
    try {
      _busyLabel = 'Logging in…';
      notifyListeners();
      gameClient.jar.clear();
      final result = await gameClient.login(_config);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final active = UserSession(
        userId: _config.userId,
        accessCode: _config.accessCode.trim(),
        loginId: result.loginId,
        loginDateTime: result.loginDateTime,
        loginAtMs: nowMs,
        regionId: _config.regionId,
        placeId: _config.placeId,
        clientId: _config.clientId.trim(),
        token: _config.token,
        cookies: gameClient.jar.values,
        fingerprint: _config.sessionFingerprint,
      );
      _session = active;
      _snapshot = null;
      _now = DateTime.now();
      await _persistSession();
      addLog(
        LogLevel.success,
        'Login successful',
        'loginId=${result.loginId} · Syncing now. Writes unlock in 60 seconds.',
      );
      await _fetchSnapshot(active);
      return true;
    } on PowerOnException catch (error) {
      addLog(LogLevel.error, 'PowerOn failed', error.message);
      return false;
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        'Login failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Unexpected login error', '$error');
      return false;
    } finally {
      _busyLogin = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// QR login: decoded QR data → aimedb (userID/token) → `GetUserPreviewApi`.
  ///
  /// When [previewMode] is true, stop at the read-only summary without calling `UserLoginApi`.
  /// Normal login continues with `UserLoginApi` and starts the 60-second cooldown.
  /// If `preview.isLogin` indicates active play, normal login also stops at the preview
  /// to avoid interrupting the session on the cabinet.
  Future<bool> loginWithQr(String qrInput, {bool previewMode = false}) =>
      _loginWithPreview(qrInput: qrInput.trim(), previewMode: previewMode);

  Future<bool> loginWithCard(CardRequest card, {bool previewMode = false}) =>
      _loginWithPreview(card: card, previewMode: previewMode);

  Future<bool> _loginWithPreview({
    String qrInput = '',
    CardRequest? card,
    required bool previewMode,
  }) async {
    if (_busyLogin || _busyLogout || _busyPowerOn) return false;
    if (_session != null) {
      addLog(LogLevel.warning, 'Login skipped', 'A session is already active. Refresh account data instead.');
      notifyListeners();
      return false;
    }
    if (card == null && qrInput.isEmpty) {
      addLog(LogLevel.error, 'Pre-login check failed', 'QR code data is required');
      notifyListeners();
      return false;
    }
    final config = _config;
    final errors = card == null
        ? config.qrConnectionErrors()
        : config.connectionErrors(requireAccount: false);
    if (errors.isNotEmpty) {
      addLog(LogLevel.error, 'Pre-login check failed', errors.join('; '));
      notifyListeners();
      return false;
    }

    _busyLogin = true;
    var stage = card?.method.label ?? 'QR login';
    _busyLabel = card == null ? 'Verifying QR code with aimedb…' : 'Checking $stage…';
    notifyListeners();
    try {
      final AppConfig nextConfig;
      if (card == null) {
        final aime = await aimeClient.login(config, qrInput);
        if (!aime.success) {
          addLog(LogLevel.error, 'QR login failed',
              aime.message ?? 'errorID=${aime.errorId}');
          return false;
        }
        nextConfig = config.copyWith(
          userId: aime.userId,
          accessCode: '',
          token: aime.token,
        );
      } else {
        final account = await cardClient.lookup(config, card);
        nextConfig = config.copyWith(
          userId: account.userId,
          accessCode: account.accessCode,
          token: '',
        );
      }
      if (_config != config) {
        addLog(LogLevel.warning, 'Login cancelled', 'Settings changed. Log in again.');
        return false;
      }

      stage = 'Fetch account preview';
      _busyLabel = 'Fetching account preview…';
      notifyListeners();
      gameClient.jar.clear();
      final preview = await gameClient.getUserPreview(
        nextConfig,
        userId: nextConfig.userId,
        token: nextConfig.token,
      );
      if (_config != config) {
        addLog(LogLevel.warning, 'Login cancelled', 'Settings changed. Log in again.');
        return false;
      }
      if (card != null && (preview.errorId != 0 || preview.userId != nextConfig.userId)) {
        throw AimeLoginException('The game server could not confirm the card account.');
      }

      if (previewMode || preview.isLogin) {
        _config = nextConfig;
        _preview = preview;
        _session = null;
        _snapshot = null;
        _now = DateTime.now();
        await _persistConfig();
        await _persistSession();
        if (previewMode) {
          addLog(
            LogLevel.success,
            'Preview loaded',
            '${preview.displayName} · Rating ${preview.playerRating}',
          );
        } else {
          addLog(LogLevel.warning, 'This account is in play. Only the preview was loaded.');
        }
        return true;
      }

      stage = 'Log in to game server';
      _busyLabel = 'Logging in to the game server…';
      notifyListeners();
      gameClient.jar.clear();
      final result = await gameClient.login(nextConfig);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final active = UserSession(
        userId: nextConfig.userId,
        accessCode: nextConfig.accessCode.trim(),
        loginId: result.loginId,
        loginDateTime: result.loginDateTime,
        loginAtMs: nowMs,
        regionId: nextConfig.regionId,
        placeId: nextConfig.placeId,
        clientId: nextConfig.clientId.trim(),
        token: nextConfig.token,
        cookies: gameClient.jar.values,
        fingerprint: nextConfig.sessionFingerprint,
      );
      _config = nextConfig;
      _preview = null;
      _session = active;
      _snapshot = null;
      _now = DateTime.now();
      await _persistConfig();
      await _persistSession();
      addLog(
        LogLevel.success,
        'Login successful',
        '${preview.displayName} · loginId=${result.loginId} · Syncing now. Writes unlock in 60 seconds.',
      );
      await _fetchSnapshot(active);
      return true;
    } on FormatException catch (error) {
      addLog(LogLevel.error, card == null ? 'Could not parse QR code' : 'Invalid card input', error.message);
      return false;
    } on AimeLoginException catch (error) {
      addLog(
        LogLevel.error,
        '$stage failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on PowerOnException catch (error) {
      addLog(LogLevel.error, '$stage failed', error.message);
      return false;
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '$stage failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, '$stage error', '$error');
      return false;
    } finally {
      _busyLogin = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// Continue with the preview's QR token or card access code.
  Future<bool> loginFromPreview() async {
    final preview = _preview;
    if (_session != null) {
      addLog(LogLevel.warning, 'Login skipped', 'A session is already active. Refresh account data instead.');
      notifyListeners();
      return false;
    }
    if (preview == null) {
      addLog(LogLevel.warning, 'Login skipped', 'No preview available. Log in first.');
      notifyListeners();
      return false;
    }
    if (_busyLogin || _busyLogout || _busyPowerOn) return false;
    final errors = _config.hasAccount
        ? _config.connectionErrors()
        : _config.qrConnectionErrors();
    if (errors.isNotEmpty) {
      addLog(LogLevel.error, 'Pre-login check failed', errors.join('; '));
      notifyListeners();
      return false;
    }

    _busyLogin = true;
    _busyLabel = 'Logging in to the game server…';
    notifyListeners();
    try {
      gameClient.jar.clear();
      final result = await gameClient.login(_config);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final active = UserSession(
        userId: _config.userId,
        accessCode: _config.accessCode.trim(),
        loginId: result.loginId,
        loginDateTime: result.loginDateTime,
        loginAtMs: nowMs,
        regionId: _config.regionId,
        placeId: _config.placeId,
        clientId: _config.clientId.trim(),
        token: _config.token,
        cookies: gameClient.jar.values,
        fingerprint: _config.sessionFingerprint,
      );
      _session = active;
      _preview = null;
      _snapshot = null;
      _now = DateTime.now();
      await _persistSession();
      addLog(
        LogLevel.success,
        'Login successful',
        '${preview.displayName} · loginId=${result.loginId} · Syncing now. Writes unlock in 60 seconds.',
      );
      await _fetchSnapshot(active);
      return true;
    } on PowerOnException catch (error) {
      addLog(LogLevel.error, 'Game server login failed', error.message);
      return false;
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        'Game server login failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Game server login error', '$error');
      return false;
    } finally {
      _busyLogin = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// Exit read-only preview. Skip `UserLogoutApi` because there is no game server session.
  void clearPreview() {
    if (_preview == null) return;
    _preview = null;
    gameClient.jar.clear();
    addLog(LogLevel.info, 'Exited preview mode', 'UserLogoutApi was not called');
    notifyListeners();
  }

  Future<bool> logout() async {
    final active = _session;
    if (active == null) {
      addLog(LogLevel.warning, 'Logout skipped', 'No active session');
      notifyListeners();
      return false;
    }
    if (_busyLogout || _busyLogin || _busyRefresh || _busyWrite) {
      addLog(LogLevel.warning, 'Logout pending', 'Wait for the current operation to finish before logging out.');
      notifyListeners();
      return false;
    }
    _busyLogout = true;
    _busyLabel = 'Waiting 2 seconds before logout…';
    notifyListeners();
    addLog(LogLevel.info, 'Logout started', 'Sending the logout request after the required 2-second wait');
    try {
      await Future<void>.delayed(
        const Duration(seconds: IchinoDefaults.logoutDelaySeconds),
      );
      _busyLabel = 'Logging out…';
      notifyListeners();
      await gameClient.logout(_config, active);
      _session = null;
      _preview = null;
      _snapshot = null;
      gameClient.jar.clear();
      await _persistSession();
      addLog(LogLevel.success, 'Logged out', 'Session ended');
      return true;
    } on ApiException catch (error) {
      addLog(LogLevel.error, 'Logout failed', '${error.message} · Session kept. Select Log out to retry.');
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Unexpected logout error', '$error');
      return false;
    } finally {
      _busyLogout = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// End the current game session after `UpsertUserAllApi` succeeds.
  ///
  /// Send `UserLogoutApi` and clear the local session and snapshot even if logout fails.
  /// This prevents further writes from the same session.
  Future<bool> _logoutAfterWrite(UserSession active, String label) async {
    if (_session != active) return false;
    _busyLabel = 'Write successful. Logging out…';
    notifyListeners();
    var ok = false;
    try {
      final result = await gameClient.logout(_config, active);
      ok = result.returnCode == 1;
      if (ok) {
        addLog(LogLevel.success, 'Logged out automatically', label);
      } else {
        addLog(
          LogLevel.error,
          'Unexpected automatic logout response',
          'UserLogoutApi returnCode=${result.returnCode}',
        );
      }
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        'Automatic logout failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
    } on Object catch (error) {
      addLog(LogLevel.error, 'Automatic logout error', '$error');
    } finally {
      if (_session == active) {
        _session = null;
        _preview = null;
        _snapshot = null;
        gameClient.jar.clear();
        await _persistSession();
      }
    }
    return ok;
  }

  /// Fetch PowerOn data without saving it. After the user confirms, call
  /// [applyPowerOnResult].
  Future<PowerOnResult?> powerOnFetch() async {
    if (_busyPowerOn || _busyLogin || _busyLogout) return null;
    if (!AppConfig.isValidHttpUrl(_config.powerOnUrl)) {
      addLog(LogLevel.error, 'Invalid PowerOn settings', 'Enter a valid HTTP or HTTPS PowerOn URL');
      notifyListeners();
      return null;
    }
    _busyPowerOn = true;
    _busyLabel = 'Fetching region and arcade details from PowerOn…';
    notifyListeners();
    try {
      final result = await powerOnClient.send(_config);
      addLog(
        LogLevel.success,
        'PowerOn response',
        'Awaiting confirmation · Region ID=${result.regionId} · Region=${result.regionName} · Region details=${result.regionInfo} · clientId=${result.clientId} · Arcade=${result.placeName}',
      );
      return result;
    } on PowerOnException catch (error) {
      addLog(LogLevel.error, 'PowerOn failed', error.message);
      return null;
    } on Object catch (error) {
      addLog(LogLevel.error, 'PowerOn error', '$error');
      return null;
    } finally {
      _busyPowerOn = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// Save the PowerOn response to the current settings after confirmation.
  Future<bool> applyPowerOnResult(PowerOnResult result) async {
    if (_busyPowerOn || _busyLogin || _busyLogout) return false;
    final next = _configWithPowerOn(_config, result);
    await updateConfig(next);
    addLog(
      LogLevel.success,
      'PowerOn settings applied',
      'Region ID=${result.regionId} · Region=${result.regionName} · Arcade=${result.placeName} · Server address unchanged',
    );
    return true;
  }

  Future<bool> refreshSnapshot() async {
    final active = _session;
    if (active == null) {
      addLog(
        LogLevel.warning,
        'Refresh skipped',
        isPreviewOnly ? 'Preview mode has no game server session. Account sync is unavailable.' : 'Logged out',
      );
      notifyListeners();
      return false;
    }
    if (_busyLogout || _busyLogin || _busyRefresh || _busyWrite) return false;
    return _fetchSnapshot(active);
  }

  /// Fetch the account snapshot. Get requests are exempt from the 60-second write cooldown.
  /// Login also calls this directly, so the caller ensures a session without checking `_busyLogin` here.
  Future<bool> _fetchSnapshot(UserSession active) async {
    if (_busyRefresh || _session != active) return false;
    _busyRefresh = true;
    _busyLabel = 'Syncing account data…';
    notifyListeners();
    try {
      final snapshot = await repository.fetchSnapshot(_config);
      if (_session != active) {
        addLog(LogLevel.warning, 'Sync results discarded', 'Session changed during sync');
        return false;
      }
      _snapshot = snapshot;
      addLog(
        LogLevel.success,
        'Account data synced',
        '${snapshot.userName} · Rating ${snapshot.playerRating} · Scores: ${snapshot.musicCount} · Items: ${snapshot.itemList.length}',
      );
      for (final warning in snapshot.warnings) {
        addLog(LogLevel.warning, 'Sync warning', warning);
      }
      if (snapshot.hasBlockingTickets) {
        addLog(
          LogLevel.warning,
          'Unused regular tickets detected',
          'Writes paused. Discard tickets from the Overview banner or refresh after discarding them elsewhere.',
        );
      }
      return true;
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        'Account sync failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Unexpected account sync error', '$error');
      return false;
    } finally {
      _busyRefresh = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  String _ticketLabel(int ticketId) {
    switch (ticketId) {
      case 2:
        return '2× ticket';
      case 3:
        return '3× ticket';
      case 5:
        return '5× ticket';
      default:
        return 'Ticket #$ticketId';
    }
  }

  Future<WriteResult> _performWrite(
    String label,
    UserAllMutator mutate, {
    List<Map<String, dynamic>> playlogs = const <Map<String, dynamic>>[],
    bool allowTicketBlocked = false,
  }) async {
    final gate = writeBlockedReason(allowTicketDestroy: allowTicketBlocked);
    if (gate != null) {
      return WriteResult.failure(
        gate,
        blockedByTickets: ticketBlocked && !allowTicketBlocked,
      );
    }
    final active = _session!;
    final snapshot = _snapshot!;
    _busyWrite = true;
    _busyLabel = label;
    notifyListeners();
    try {
      final freshTickets = await repository.fetchItemKind(12, _config);
      final freshCharges = await repository.fetchUserCharge(_config);
      if (_session != active) {
        return WriteResult.failure('Session changed during the operation. Log in again.');
      }
      final baseAll = snapshot.deepCloneUserAll();
      final baseItems = AccountSnapshot.listOf(baseAll, 'userItemList');
      final kept = baseItems
          .where((item) => ((item['itemKind'] as num?)?.toInt() ?? 0) != 12)
          .toList();
      final ticketMaps = freshTickets
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      baseAll['userItemList'] = <dynamic>[...kept, ...ticketMaps];
      baseAll['userChargeList'] = freshCharges
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final preflight = snapshot.copyWith(
        userAll: baseAll,
        refreshedAt: DateTime.now(),
      );
      _snapshot = preflight;
      if (!allowTicketBlocked && MutationEngine.hasStandardTickets(baseAll)) {
        addLog(
          LogLevel.warning,
          'Blocked by tickets',
          'Unused regular tickets (2×/3×/5×) blocked this request: $label',
        );
        return WriteResult.failure(
          'Unused regular tickets are blocking writes. Discard them and try again.',
          blockedByTickets: true,
        );
      }
      final working = preflight.deepCloneUserAll();
      final mutationError = mutate(working);
      // MutationEngine returns an empty string on success. Some callbacks return null.
      // Only a nonempty string indicates a validation or mutation error.
      if (mutationError != null && mutationError.isNotEmpty) {
        return WriteResult.failure(mutationError);
      }

      // As in Ichino-master, UpsertUserAll requires filtered userData, userOption and
      // userRating, plus an isNewItemList flag for each userItemList row.
      final builder = UserAllPayloadBuilder(_config);
      final packet = builder.build(
        userId: _config.userId,
        loginId: active.loginId,
        loginDateTime: active.loginDateTime,
        userAll: working,
        playlogList: playlogs,
      );
      final itemPatch = UserAllPayloadBuilder.diffItemList(
        baseline: AccountSnapshot.listOf(preflight.userAll, 'userItemList'),
        current: AccountSnapshot.listOf(working, 'userItemList'),
      );
      builder.applyItemListPatch(
        packet,
        items: itemPatch.items,
        newFlags: itemPatch.flags,
      );
      final musicPatch = UserAllPayloadBuilder.diffMusicDetails(
        baseline: AccountSnapshot.listOf(
          preflight.userAll,
          'userMusicDetailList',
        ),
        current: AccountSnapshot.listOf(working, 'userMusicDetailList'),
      );
      if (musicPatch.items.isNotEmpty) {
        builder.applyMusicDetailPatch(
          packet,
          musicDetails: musicPatch.items,
          newFlags: musicPatch.flags,
        );
      }
      await repository.upsertUserAll(
        _config,
        loginId: active.loginId,
        loginDateTime: active.loginDateTime,
        userAll: packet['upsertUserAll'] as Map<String, dynamic>,
        playlogList: (packet['userPlaylogList'] as List)
            .whereType<Map>()
            .map((entry) => Map<String, dynamic>.from(entry))
            .toList(),
      );
      if (_session != active) {
        return WriteResult.failure('Session changed during the operation. Log in again.');
      }
      _snapshot = preflight.copyWith(
        userAll: working,
        refreshedAt: DateTime.now(),
      );
      addLog(LogLevel.success, 'UpsertUserAll succeeded', label);
      final loggedOut = await _logoutAfterWrite(active, label);
      if (!loggedOut) {
        return WriteResult.success('$label sent · Automatic logout failed. Local session ended.');
      }
      return WriteResult.success('$label sent · Logged out automatically');
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '$label failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return WriteResult.failure(error.message);
    } on Object catch (error) {
      addLog(LogLevel.error, '$label error', '$error');
      return WriteResult.failure('Operation failed: $error');
    } finally {
      _busyWrite = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  Future<WriteResult> issueTicket({
    required int ticketId,
    required int quantity,
    bool collection = false,
  }) {
    final quantityError = MutationEngine.validateQuantity(quantity);
    if (quantityError.isNotEmpty) {
      return Future<WriteResult>.value(WriteResult.failure(quantityError));
    }
    if (!collection && quantity != 1) {
      return Future<WriteResult>.value(WriteResult.failure('Only 1 regular ticket can be sent at a time'));
    }
    if (!collection && !kStandardTicketIds.contains(ticketId)) {
      return Future<WriteResult>.value(
        WriteResult.failure('Regular tickets support only IDs 2, 3 and 5 (2×, 3× and 5×)'),
      );
    }
    if (collection && kStandardTicketIds.contains(ticketId)) {
      return Future<WriteResult>.value(
        WriteResult.failure('Use Regular tickets for IDs 2, 3 and 5'),
      );
    }
    final label = collection
        ? 'Send collectible ticket #$ticketId ×$quantity'
        : 'Send ${_ticketLabel(ticketId)} ×$quantity';
    if (!collection) {
      // The latest client and Ichino-master send paid tickets via UpsertUserChargelogApi
      // (userCharge + userChargelog) instead of userItemList (itemKind 12).
      return _issuePaidTicket(label, ticketId);
    }
    return _performWrite(
      label,
      (all) => MutationEngine.addItemQuantity(
        all,
        kind: 12,
        itemId: ticketId,
        quantity: quantity,
      ),
    );
  }

  Future<WriteResult> _issuePaidTicket(String label, int ticketId) async {
    final gate = writeBlockedReason();
    if (gate != null) {
      return WriteResult.failure(gate, blockedByTickets: ticketBlocked);
    }
    final active = _session!;
    final snapshot = _snapshot;
    _busyWrite = true;
    _busyLabel = label;
    notifyListeners();
    try {
      final freshCharges = await repository.fetchUserCharge(_config);
      if (_session != active) {
        return WriteResult.failure('Session changed during the operation. Log in again.');
      }
      AccountSnapshot? refreshed;
      if (snapshot != null) {
        final nextAll = snapshot.deepCloneUserAll();
        nextAll['userChargeList'] = freshCharges
            .map((entry) => Map<String, dynamic>.from(entry))
            .toList();
        refreshed = snapshot.copyWith(
          userAll: nextAll,
          refreshedAt: DateTime.now(),
        );
        _snapshot = refreshed;
      }
      if (refreshed != null &&
          MutationEngine.hasStandardTickets(refreshed.userAll)) {
        addLog(LogLevel.warning, 'Blocked by tickets', 'Unused regular tickets blocked this request: $label');
        return WriteResult.failure(
          'Unused regular tickets are blocking writes. Discard them and try again.',
          blockedByTickets: true,
        );
      }

      final result = await repository.upsertUserChargeLog(
        _config,
        ticketId: ticketId,
        loginDateTime: active.loginDateTime,
        playerRating: snapshot?.playerRating ?? 0,
        playCount: snapshot?.playCount ?? 0,
      );
      if (_session != active) {
        return WriteResult.failure('Session changed during the operation. Log in again.');
      }
      final base = refreshed ?? snapshot;
      if (base != null) {
        final nextAll = base.deepCloneUserAll();
        final charges = AccountSnapshot.listOf(nextAll, 'userChargeList');
        var found = false;
        for (var index = 0; index < charges.length; index++) {
          if (GameClient.asInt(charges[index]['chargeId']) == ticketId) {
            charges[index] = <String, dynamic>{
              ...charges[index],
              ...result.userCharge,
            };
            found = true;
            break;
          }
        }
        if (!found) {
          charges.add(Map<String, dynamic>.from(result.userCharge));
        }
        nextAll['userChargeList'] = charges;
        _snapshot = base.copyWith(
          userAll: nextAll,
          refreshedAt: DateTime.now(),
        );
      }
      addLog(LogLevel.success, 'UpsertUserChargelog succeeded', label);
      return WriteResult.success('$label sent');
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '$label failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return WriteResult.failure(error.message);
    } on Object catch (error) {
      addLog(LogLevel.error, '$label error', '$error');
      return WriteResult.failure('Operation failed: $error');
    } finally {
      _busyWrite = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  Future<WriteResult> issueCollection({
    required int kind,
    required int itemId,
    required int quantity,
  }) {
    final quantityError = MutationEngine.validateQuantity(quantity);
    if (quantityError.isNotEmpty) {
      return Future<WriteResult>.value(WriteResult.failure(quantityError));
    }
    if (!kCollectionKinds.contains(kind)) {
      return Future<WriteResult>.value(
        WriteResult.failure('Only nameplates, titles, icons and backgrounds are supported'),
      );
    }
    if (_snapshot?.ownsItem(kind, itemId) ?? false) {
      return Future<WriteResult>.value(
        WriteResult.failure('You can only grant collectibles you do not already own'),
      );
    }
    final labelText = _mapping?.collectionLabels[kind] ?? 'Collectibles';
    return _performWrite(
      'Send $labelText #$itemId ×$quantity',
      (all) => MutationEngine.addCollection(
        all,
        kind: kind,
        itemId: itemId,
        quantity: quantity,
      ),
    );
  }

  Future<WriteResult> addPartner(int partnerId) {
    if (partnerId <= 0) {
      return Future<WriteResult>.value(WriteResult.failure('Travel partner ID must be a positive integer'));
    }
    final partner = _mapping?.partnerById(partnerId);
    final name = partner == null
        ? '#$partnerId'
        : '${partner.name} ($partnerId)';
    return _performWrite(
      'Add travel partner: $name',
      (all) => MutationEngine.addPartner(all, partnerId),
    );
  }

  Future<WriteResult> setRating({int? playerRating, int? previewRating}) {
    return _performWrite(
      'Change rating / preview rating',
      (all) => MutationEngine.setRating(
        all,
        playerRating: playerRating,
        previewRating: previewRating,
      ),
    );
  }

  Future<WriteResult> setMileage(int mileage) {
    return _performWrite(
      'Set mai-Miles to $mileage',
      (all) => MutationEngine.setMileage(all, mileage),
    );
  }

  Future<WriteResult> unlockSongs(
    Iterable<int> musicIds, {
    required bool base,
    required bool master,
    required bool remaster,
  }) {
    return _performWrite(
      'Unlock songs: ${musicIds.length}',
      (all) => MutationEngine.unlockSongs(
        all,
        musicIds,
        base: base,
        master: master,
        remaster: remaster,
      ),
    );
  }

  Future<WriteResult> sendGiftSongs(Iterable<int> musicIds) {
    final ids = musicIds.toSet();
    return _performWrite(
      'Send song gifts: ${ids.length}',
      (all) => MutationEngine.sendGiftSongs(all, ids),
    );
  }

  String _formatPlayDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _formatUserPlayDate(DateTime value) =>
      '${_formatPlayDate(value)} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}:${value.second.toString().padLeft(2, '0')}.${(value.millisecond ~/ 100)}';

  Future<WriteResult> deleteScore(int musicId, int level) async {
    final gate = writeBlockedReason();
    if (gate != null) {
      return WriteResult.failure(gate, blockedByTickets: ticketBlocked);
    }
    final active = _session;
    if (active == null) {
      return WriteResult.failure('Log in first');
    }
    final now = DateTime.now();
    final playlog = MutationEngine.buildZeroScorePlaylog(
      config: _config,
      loginId: active.loginId,
      loginDateTime: active.loginDateTime,
      musicId: musicId,
      level: level,
      playDate: _formatPlayDate(now),
      userPlayDate: _formatUserPlayDate(now),
    );
    final song = _mapping?.songById(musicId);
    final label = 'Delete score for “${song?.name ?? musicId}” at difficulty $level';
    return _performWrite(label, (all) {
      final deleted = MutationEngine.zeroScore(all, musicId, level);
      if (deleted == null) return 'No score found for this song and difficulty';
      return null;
    }, playlogs: <Map<String, dynamic>>[playlog]);
  }

  Future<WriteResult> destroyTickets() {
    final count = _snapshot?.blockingTickets.length ?? 0;
    return _performWrite('Discard unused regular tickets: $count', (all) {
      final cleared = MutationEngine.destroyStandardTickets(all);
      if (cleared == 0) return 'No unused regular tickets to discard';
      return null;
    }, allowTicketBlocked: true);
  }

  Future<bool> chimeAlive() async {
    if (_busyChime) return false;
    _busyChime = true;
    _busyLabel = 'Checking Chime…';
    notifyListeners();
    try {
      await chimeClient.alive(_config);
      addLog(
        LogLevel.success,
        'Chime health check passed',
        ChimeClient.aliveUrl(_config.chimeEndpoint),
      );
      return true;
    } on ChimeException catch (error) {
      addLog(LogLevel.error, 'Chime health check failed', error.message);
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Chime health check error', '$error');
      return false;
    } finally {
      _busyChime = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  Future<ChimeLookupResult?> chimeLookup({
    required String qrCode,
    int? timestamp,
  }) async {
    if (_busyChime) return null;
    if (qrCode.trim().isEmpty) {
      addLog(LogLevel.warning, 'Chime lookup skipped', 'Enter a QR code or access code');
      notifyListeners();
      return null;
    }
    _busyChime = true;
    _busyLabel = 'Looking up Chime user…';
    notifyListeners();
    try {
      final result = await chimeClient.lookup(
        _config,
        qrCode: qrCode.trim(),
        timestamp: timestamp,
      );
      _lastChime = result;
      addLog(
        LogLevel.success,
        'Chime lookup succeeded',
        'userID=${result.userId} · errorID=${result.errorId} · key=${result.key}',
      );
      if (result.verified) {
        addLog(LogLevel.success, 'Chime salt verified', 'SHA-256 signature matches the response key');
      } else {
        addLog(
          LogLevel.warning,
          'Chime salt verification failed',
          _config.chimeSalt.isEmpty
              ? 'Chime salt is empty. Showing only the response key.'
              : 'Response key differs from the local result (expected ${result.expectedKey})',
        );
      }
      return result;
    } on ChimeException catch (error) {
      addLog(
        LogLevel.error,
        'Chime lookup failed',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return null;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Chime lookup error', '$error');
      return null;
    } finally {
      _busyChime = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  Future<void> applyChimeAccount({
    required int userId,
    required String accessCode,
  }) async {
    await updateConfig(
      _config.copyWith(userId: userId, accessCode: accessCode),
    );
    addLog(
      LogLevel.info,
      'Chime account details filled in',
      'userId=$userId · accessCode=$accessCode',
    );
  }

  void _onOptProgress(String phase, int current, int? total) {
    _optPhase = phase;
    _optCurrent = current;
    _optTotal = total;
    notifyListeners();
  }

  Future<OptOperationResult?> downloadAndUnpackOpt(String url) {
    return _runOpt(
      () => optService.downloadAndUnpack(url, onProgress: _onOptProgress),
    );
  }

  Future<OptOperationResult?> unpackLocalOpt(File file) {
    return _runOpt(
      () => optService.unpackLocal(file, onProgress: _onOptProgress),
    );
  }

  /// Use the amdaemon DLI flow to fetch the OPT URL and extract the download.
  Future<OptOperationResult?> downloadOptFromDelivery() {
    return _runOpt(() async {
      final urls = await optDeliveryClient.fetchOptionUrls(
        _config,
        onProgress: _onOptProgress,
      );
      if (urls.isEmpty) {
        throw const OptDeliveryException('No OPT download URL found');
      }
      _onOptProgress('Downloading OPT', 0, null);
      return optService.downloadAndUnpack(
        urls.first.toString(),
        onProgress: _onOptProgress,
      );
    });
  }

  /// Merge and save the extracted OPT mapping in Ichino Mapping.
  Future<bool> importOptMapping(A000Mapping mapping) async {
    if (mapping.isEmpty) return false;
    try {
      await mappingRepository.importMapping(mapping);
      _mapping = await mappingRepository.loadActive();
      addLog(
        LogLevel.success,
        'Ichino Mapping updated',
        describeOptMapping(mapping),
      );
      notifyListeners();
      return true;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Could not update Ichino Mapping', '$error');
      notifyListeners();
      return false;
    }
  }

  Future<OptOperationResult?> _runOpt(
    Future<OptOperationResult> Function() action,
  ) async {
    if (_busyOpt) return null;
    _busyOpt = true;
    _optPhase = 'Preparing';
    _optCurrent = 0;
    _optTotal = null;
    _busyLabel = 'Downloading and extracting OPT…';
    notifyListeners();
    try {
      final result = await action();
      _lastOpt = result;
      addLog(
        LogLevel.success,
        'OPT extraction complete',
        'code=${result.header.optionCode} · ${result.fileCount} files · ${result.totalBytes} bytes → ${result.outputPath}',
      );
      return result;
    } on OptDeliveryException catch (error) {
      addLog(LogLevel.error, 'OPT download failed', error.message);
      return null;
    } on OptFormatException catch (error) {
      addLog(LogLevel.error, 'OPT processing failed', error.message);
      return null;
    } on Object catch (error) {
      addLog(LogLevel.error, 'OPT processing error', '$error');
      return null;
    } finally {
      _busyOpt = false;
      _busyLabel = null;
      _optPhase = '';
      notifyListeners();
    }
  }
}
