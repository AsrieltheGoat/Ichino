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

  factory WriteResult.success([String message = '已发送']) =>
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

  /// Preview 模式：已通过 aimedb 与 `GetUserPreviewApi` 拿到概要，但没有发送
  /// `UserLoginApi`，因此只读且不能同步/写入账号数据。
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
        addLog(LogLevel.error, '配置读取失败', '$error');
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
                '已迁移旧版配置',
                '已迁移服务器、加密参数、地区与 Chime 配置；账号信息需重新填写',
              );
            }
          }
        } on Object catch (error) {
          addLog(LogLevel.error, '旧版配置迁移失败', '$error');
        }
      }
    }
    if (_mapping == null) {
      try {
        _mapping = await mappingRepository.loadActive();
      } on Object catch (error) {
        addLog(LogLevel.error, 'mapping 读取失败', '$error');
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
        addLog(LogLevel.error, '会话恢复失败', '$error');
      }
    }
    final cachedAliases = _prefs!.getString(_songAliasKey);
    if (cachedAliases != null && cachedAliases.isNotEmpty) {
      try {
        _songAliases.addAll(SongAliasService.decodeCache(cachedAliases));
      } on Object catch (error) {
        addLog(LogLevel.warning, '歌曲别名缓存读取失败', '$error');
      }
    }
    _now = DateTime.now();
    _initialized = true;
    notifyListeners();
    // 恢复的会话立即尝试同步账号数据；Get 请求不受登录冷却限制。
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
        addLog(LogLevel.success, '歌曲别名已更新', '共 ${aliases.length} 首歌曲有别名');
      }
    } on Object catch (error) {
      if (!silent && !_disposed) {
        addLog(LogLevel.error, '歌曲别名加载失败', '$error');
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

  /// 只有登录后的 60 秒冷却期间才需要计时刷新；空闲时不再唤醒定时器，
  /// 避免整棵界面被无条件周期重建。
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
    // 倒计时只驱动订阅了 clock 的小范围界面（总览倒计时/门禁横幅/侧栏状态），
    // 不再让整页与整个 Shell 跟着每秒重建。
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
      addLog(LogLevel.warning, '连接参数已变更', '旧会话已在本机失效，请按新的服务器/账号参数重新登录');
    }
    if (_preview != null &&
        (next.sessionFingerprint != previous.sessionFingerprint ||
            next.token != previous.token)) {
      _preview = null;
      addLog(LogLevel.warning, '连接参数已变更', 'Preview 概要已失效，请重新扫码登录');
    }
    await _persistConfig();
    notifyListeners();
  }

  Future<bool> importConfigText(String raw) async {
    try {
      final imported = AppConfig.parseCompatibleText(raw);
      if (!imported.hasConnectionInfo) {
        addLog(LogLevel.warning, '配置导入失败', '配置中没有任何连接信息');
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
      addLog(LogLevel.success, '配置已导入', '已导入兼容配置');
      return true;
    } on Object catch (error) {
      addLog(LogLevel.error, '配置导入失败', '$error');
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
    if (_busyLogout) return '正在退出，请稍候';
    if (_preview != null && _session == null) {
      return 'Preview 模式仅可查看概要，请先登录游戏服务器';
    }
    final active = _session;
    if (active == null) return '尚未登录，请先在「总览」登录';
    if (_busyLogin) return '登录请求进行中';
    if (inCooldown) {
      return '登录后需等待 60 秒，剩余 ${formatCountdown(cooldownRemaining)}';
    }
    if (_busyRefresh) return '账号数据同步中';
    if (_busyWrite) return _busyLabel ?? '写入操作进行中';
    final current = _snapshot;
    if (current == null) return '账号数据尚未同步，请先刷新';
    if (!allowTicketDestroy && current.hasBlockingTickets) {
      return '账号仍有未用完的非收藏品票据，发包已暂停';
    }
    return null;
  }

  AppConfig _configWithPowerOn(AppConfig base, PowerOnResult result) {
    // 不使用 PowerOn 返回的服务器端点，只更新其他配置。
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
      addLog(LogLevel.warning, '登录跳过', '当前已有会话，可直接刷新账号数据');
      notifyListeners();
      return false;
    }
    final errors = _config.connectionErrors();
    if (errors.isNotEmpty) {
      addLog(LogLevel.error, '登录前检查失败', errors.join('；'));
      notifyListeners();
      return false;
    }
    _busyLogin = true;
    _busyLabel = '正在准备登录…';
    notifyListeners();
    try {
      _busyLabel = '正在登录…';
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
        '登录成功',
        'loginId=${result.loginId} · 正在立即同步账号数据，写入通道 60 秒后解锁',
      );
      await _fetchSnapshot(active);
      return true;
    } on PowerOnException catch (error) {
      addLog(LogLevel.error, 'PowerOn 失败', error.message);
      return false;
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '登录失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, '登录过程异常', '$error');
      return false;
    } finally {
      _busyLogin = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// 扫码登录：二维码解析内容 → aimedb（userID/token）→ `GetUserPreviewApi`。
  ///
  /// [previewMode] 为 true 时停在 Preview 只读概要，不发送 `UserLoginApi`；
  /// 普通模式在拿到 Preview 后继续 `UserLoginApi` 并进入 60 秒冷却。若服务器
  /// 显示该账号当前正在游玩（`preview.isLogin`），普通模式也会先停在 Preview，
  /// 避免顶掉机台上正在进行的会话。
  Future<bool> loginWithQr(String qrInput, {bool previewMode = false}) async {
    if (_busyLogin || _busyLogout || _busyPowerOn) return false;
    if (_session != null) {
      addLog(LogLevel.warning, '登录跳过', '当前已有会话，可直接刷新账号数据');
      notifyListeners();
      return false;
    }
    final input = qrInput.trim();
    if (input.isEmpty) {
      addLog(LogLevel.error, '登录前检查失败', '二维码解析内容不能为空');
      notifyListeners();
      return false;
    }
    final errors = _config.qrConnectionErrors();
    if (errors.isNotEmpty) {
      addLog(LogLevel.error, '登录前检查失败', errors.join('；'));
      notifyListeners();
      return false;
    }

    _busyLogin = true;
    _busyLabel = previewMode ? '正在准备 Preview 模式…' : '正在验证二维码…';
    notifyListeners();
    var stage = '扫码登录';
    try {
      _busyLabel = '正在向 aimedb 验证二维码…';
      notifyListeners();
      final aime = await aimeClient.login(_config, input);
      if (!aime.success) {
        addLog(
          LogLevel.error,
          '扫码登录失败',
          aime.message ?? 'errorID=${aime.errorId}',
        );
        return false;
      }

      final nextConfig = _config.copyWith(
        userId: aime.userId,
        accessCode: '',
        token: aime.token,
      );

      stage = '获取 Preview 概要';
      _busyLabel = '正在获取 Preview 概要…';
      notifyListeners();
      gameClient.jar.clear();
      final preview = await gameClient.getUserPreview(
        nextConfig,
        userId: aime.userId,
        token: aime.token,
      );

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
            'Preview 模式已加载',
            '${preview.displayName} · Rating ${preview.playerRating}',
          );
        } else {
          addLog(LogLevel.warning, '检测到账号正在游玩，因此仅加载 Preview 概要。');
        }
        return true;
      }

      stage = '登录游戏服务器';
      _busyLabel = '正在登录游戏服务器…';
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
        '登录成功',
        '${preview.displayName} · loginId=${result.loginId} · 正在立即同步账号数据，写入通道 60 秒后解锁',
      );
      await _fetchSnapshot(active);
      return true;
    } on FormatException catch (error) {
      addLog(LogLevel.error, '二维码解析失败', error.message);
      return false;
    } on AimeLoginException catch (error) {
      addLog(
        LogLevel.error,
        '扫码登录失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on PowerOnException catch (error) {
      addLog(LogLevel.error, '$stage失败', error.message);
      return false;
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '$stage失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, '$stage异常', '$error');
      return false;
    } finally {
      _busyLogin = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// 从 Preview 状态继续执行 `UserLoginApi`，复用扫码得到的令牌。
  Future<bool> loginFromPreview() async {
    final preview = _preview;
    if (_session != null) {
      addLog(LogLevel.warning, '登录跳过', '当前已有会话，可直接刷新账号数据');
      notifyListeners();
      return false;
    }
    if (preview == null) {
      addLog(LogLevel.warning, '登录跳过', '当前没有 Preview 概要，请先扫码登录');
      notifyListeners();
      return false;
    }
    if (_busyLogin || _busyLogout || _busyPowerOn) return false;
    final errors = _config.qrConnectionErrors();
    if (errors.isNotEmpty) {
      addLog(LogLevel.error, '登录前检查失败', errors.join('；'));
      notifyListeners();
      return false;
    }

    _busyLogin = true;
    _busyLabel = '正在登录游戏服务器…';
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
        '登录成功',
        '${preview.displayName} · loginId=${result.loginId} · 正在立即同步账号数据，写入通道 60 秒后解锁',
      );
      await _fetchSnapshot(active);
      return true;
    } on PowerOnException catch (error) {
      addLog(LogLevel.error, '登录游戏服务器失败', error.message);
      return false;
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '登录游戏服务器失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, '登录游戏服务器异常', '$error');
      return false;
    } finally {
      _busyLogin = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// 退出 Preview 只读状态。没有登录游戏服务器，因此不会发送 `UserLogoutApi`。
  void clearPreview() {
    if (_preview == null) return;
    _preview = null;
    gameClient.jar.clear();
    addLog(LogLevel.info, '已退出 Preview 模式', '未发送 UserLogoutApi');
    notifyListeners();
  }

  Future<bool> logout() async {
    final active = _session;
    if (active == null) {
      addLog(LogLevel.warning, '退出跳过', '当前没有已登录会话');
      notifyListeners();
      return false;
    }
    if (_busyLogout || _busyLogin || _busyRefresh || _busyWrite) {
      addLog(LogLevel.warning, '退出等待', '当前操作进行中，请等待其完成后再点击退出');
      notifyListeners();
      return false;
    }
    _busyLogout = true;
    _busyLabel = '点击退出后等待 2 秒…';
    notifyListeners();
    addLog(LogLevel.info, '退出流程开始', '按要求等待 2 秒后发送退出请求');
    try {
      await Future<void>.delayed(
        const Duration(seconds: IchinoDefaults.logoutDelaySeconds),
      );
      _busyLabel = '正在退出…';
      notifyListeners();
      await gameClient.logout(_config, active);
      _session = null;
      _preview = null;
      _snapshot = null;
      gameClient.jar.clear();
      await _persistSession();
      addLog(LogLevel.success, '退出成功', '会话已结束');
      return true;
    } on ApiException catch (error) {
      addLog(LogLevel.error, '退出失败', '${error.message} · 当前会话已保留，可再次点击退出重试');
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, '退出流程异常', '$error');
      return false;
    } finally {
      _busyLogout = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// `UpsertUserAllApi` 成功后必须退出当前游戏会话。
  ///
  /// 发送 `UserLogoutApi` 并清空本地会话与快照；即使退出请求返回异常，
  /// 也不会继续保留已写入的登录态，避免账号停留在可继续发包的状态。
  Future<bool> _logoutAfterWrite(UserSession active, String label) async {
    if (_session != active) return false;
    _busyLabel = '写入成功，正在退出登录…';
    notifyListeners();
    var ok = false;
    try {
      final result = await gameClient.logout(_config, active);
      ok = result.returnCode == 1;
      if (ok) {
        addLog(LogLevel.success, '已自动退出登录', label);
      } else {
        addLog(
          LogLevel.error,
          '自动退出返回异常',
          'UserLogoutApi returnCode=${result.returnCode}',
        );
      }
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '自动退出失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
    } on Object catch (error) {
      addLog(LogLevel.error, '自动退出异常', '$error');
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

  /// 获取 PowerOn 返回的数据，不自动写入配置；由界面确认后再调用
  /// [applyPowerOnResult]。
  Future<PowerOnResult?> powerOnFetch() async {
    if (_busyPowerOn || _busyLogin || _busyLogout) return null;
    if (!AppConfig.isValidHttpUrl(_config.powerOnUrl)) {
      addLog(LogLevel.error, 'PowerOn 配置无效', 'PowerOn 端点需为有效的 http/https 地址');
      notifyListeners();
      return null;
    }
    _busyPowerOn = true;
    _busyLabel = 'PowerOn 获取地区与店铺信息…';
    notifyListeners();
    try {
      final result = await powerOnClient.send(_config);
      addLog(
        LogLevel.success,
        'PowerOn 返回数据',
        '等待确认是否应用 · 地区id=${result.regionId} · 地区名=${result.regionName} · 地区信息=${result.regionInfo} · clientId=${result.clientId} · 店铺=${result.placeName}',
      );
      return result;
    } on PowerOnException catch (error) {
      addLog(LogLevel.error, 'PowerOn 失败', error.message);
      return null;
    } on Object catch (error) {
      addLog(LogLevel.error, 'PowerOn 异常', '$error');
      return null;
    } finally {
      _busyPowerOn = false;
      _busyLabel = null;
      notifyListeners();
    }
  }

  /// 用户确认后，把 PowerOn 返回数据写入当前配置。
  Future<bool> applyPowerOnResult(PowerOnResult result) async {
    if (_busyPowerOn || _busyLogin || _busyLogout) return false;
    final next = _configWithPowerOn(_config, result);
    await updateConfig(next);
    addLog(
      LogLevel.success,
      'PowerOn 配置已应用',
      '地区id=${result.regionId} · 地区名=${result.regionName} · 店铺=${result.placeName} · 服务器地址保持不变',
    );
    return true;
  }

  Future<bool> refreshSnapshot() async {
    final active = _session;
    if (active == null) {
      addLog(
        LogLevel.warning,
        '刷新跳过',
        isPreviewOnly ? 'Preview 模式未登录游戏服务器，不能同步账号数据' : '尚未登录',
      );
      notifyListeners();
      return false;
    }
    if (_busyLogout || _busyLogin || _busyRefresh || _busyWrite) return false;
    return _fetchSnapshot(active);
  }

  /// 拉取账号快照。Get 请求不受 60 秒写入冷却限制；登录流程内也会直接调用，
  /// 因此这里不检查 `_busyLogin`，由调用方保证会话。
  Future<bool> _fetchSnapshot(UserSession active) async {
    if (_busyRefresh || _session != active) return false;
    _busyRefresh = true;
    _busyLabel = '正在同步账号数据…';
    notifyListeners();
    try {
      final snapshot = await repository.fetchSnapshot(_config);
      if (_session != active) {
        addLog(LogLevel.warning, '同步结果已丢弃', '同步期间会话已变更');
        return false;
      }
      _snapshot = snapshot;
      addLog(
        LogLevel.success,
        '账号数据已同步',
        '${snapshot.userName} · Rating ${snapshot.playerRating} · 歌曲记录 ${snapshot.musicCount} 条 · 道具 ${snapshot.itemList.length} 项',
      );
      for (final warning in snapshot.warnings) {
        addLog(LogLevel.warning, '同步警告', warning);
      }
      if (snapshot.hasBlockingTickets) {
        addLog(
          LogLevel.warning,
          '检测到未用完的非收藏品票据',
          '已暂停发包；可在「总览」的提示横幅中销毁票据，或销毁后再刷新',
        );
      }
      return true;
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '账号数据同步失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, '账号数据同步异常', '$error');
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
        return '2倍票';
      case 3:
        return '3倍票';
      case 5:
        return '5倍票';
      default:
        return '票据 #$ticketId';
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
        return WriteResult.failure('会话已在操作期间变更，请重新登录');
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
          '票据拦截',
          '检测到未用完的非收藏品票据（2x/3x/5x），本次「$label」未发送',
        );
        return WriteResult.failure(
          '账号仍有未用完的非收藏品票据，发包已暂停。请销毁票据后再试。',
          blockedByTickets: true,
        );
      }
      final working = preflight.deepCloneUserAll();
      final mutationError = mutate(working);
      // MutationEngine 的成功约定是返回空字符串（部分回调返回 null），
      // 只有非空字符串才代表校验/变更错误。
      if (mutationError != null && mutationError.isNotEmpty) {
        return WriteResult.failure(mutationError);
      }

      // 参考 Ichino-master：UpsertUserAll 需要清洗过的 userData / userOption /
      // userRating，且 userItemList 每一行都要有 isNewItemList 标志。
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
        return WriteResult.failure('会话已在操作期间变更，请重新登录');
      }
      _snapshot = preflight.copyWith(
        userAll: working,
        refreshedAt: DateTime.now(),
      );
      addLog(LogLevel.success, 'UpsertUserAll 成功', label);
      final loggedOut = await _logoutAfterWrite(active, label);
      if (!loggedOut) {
        return WriteResult.success('$label 已发送 · 自动退出请求异常，已结束本地会话');
      }
      return WriteResult.success('$label 已发送 · 已自动退出登录');
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '$label 失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return WriteResult.failure(error.message);
    } on Object catch (error) {
      addLog(LogLevel.error, '$label 异常', '$error');
      return WriteResult.failure('操作异常：$error');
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
      return Future<WriteResult>.value(WriteResult.failure('普通票据一次只能发 1 张'));
    }
    if (!collection && !kStandardTicketIds.contains(ticketId)) {
      return Future<WriteResult>.value(
        WriteResult.failure('非收藏品票据仅支持 id 2 / 3 / 5（2倍 / 3倍 / 5倍票）'),
      );
    }
    if (collection && kStandardTicketIds.contains(ticketId)) {
      return Future<WriteResult>.value(
        WriteResult.failure('id 2 / 3 / 5 属于非收藏品票据，请使用普通票据通道'),
      );
    }
    final label = collection
        ? '发收藏品票据 #$ticketId ×$quantity'
        : '发${_ticketLabel(ticketId)} ×$quantity';
    if (!collection) {
      // 最新客户端 / Ichino-master：付费功能票走 UpsertUserChargelogApi
      // （userCharge + userChargelog），不再写 userItemList(itemKind 12)。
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
        return WriteResult.failure('会话已在操作期间变更，请重新登录');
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
        addLog(LogLevel.warning, '票据拦截', '账号仍有未用完的非收藏品票据，本次「$label」未发送');
        return WriteResult.failure(
          '账号仍有未用完的非收藏品票据，发包已暂停。请销毁票据后再试。',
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
        return WriteResult.failure('会话已在操作期间变更，请重新登录');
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
      addLog(LogLevel.success, 'UpsertUserChargelog 成功', label);
      return WriteResult.success('$label 已发送');
    } on ApiException catch (error) {
      addLog(
        LogLevel.error,
        '$label 失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return WriteResult.failure(error.message);
    } on Object catch (error) {
      addLog(LogLevel.error, '$label 异常', '$error');
      return WriteResult.failure('操作异常：$error');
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
        WriteResult.failure('收藏品分类仅支持 姓名框 / 称号 / 头像 / 背景'),
      );
    }
    if (_snapshot?.ownsItem(kind, itemId) ?? false) {
      return Future<WriteResult>.value(
        WriteResult.failure('已拥有该收藏品，只能发放尚未拥有的收藏品'),
      );
    }
    final labelText = _mapping?.collectionLabels[kind] ?? '收藏品';
    return _performWrite(
      '发$labelText #$itemId ×$quantity',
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
      return Future<WriteResult>.value(WriteResult.failure('旅行伙伴 ID 需为正整数'));
    }
    final partner = _mapping?.partnerById(partnerId);
    final name = partner == null
        ? '#$partnerId'
        : '${partner.name} ($partnerId)';
    return _performWrite(
      '增加旅行伙伴 $name',
      (all) => MutationEngine.addPartner(all, partnerId),
    );
  }

  Future<WriteResult> setRating({int? playerRating, int? previewRating}) {
    return _performWrite(
      '修改 Rating / 预览 Rating',
      (all) => MutationEngine.setRating(
        all,
        playerRating: playerRating,
        previewRating: previewRating,
      ),
    );
  }

  Future<WriteResult> setMileage(int mileage) {
    return _performWrite(
      '设置舞里程 $mileage',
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
      '解锁歌曲 ${musicIds.length} 首',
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
      '发送礼物歌曲 ${ids.length} 首',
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
      return WriteResult.failure('尚未登录，请先登录');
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
    final label = '删除成绩「${song?.name ?? musicId}」难度 $level';
    return _performWrite(label, (all) {
      final deleted = MutationEngine.zeroScore(all, musicId, level);
      if (deleted == null) return '未找到该歌曲/难度的成绩记录';
      return null;
    }, playlogs: <Map<String, dynamic>>[playlog]);
  }

  Future<WriteResult> destroyTickets() {
    final count = _snapshot?.blockingTickets.length ?? 0;
    return _performWrite('销毁 $count 张未用完的非收藏品票据', (all) {
      final cleared = MutationEngine.destroyStandardTickets(all);
      if (cleared == 0) return '账号内没有可销毁的非收藏品票据';
      return null;
    }, allowTicketBlocked: true);
  }

  Future<bool> chimeAlive() async {
    if (_busyChime) return false;
    _busyChime = true;
    _busyLabel = 'Chime 探活…';
    notifyListeners();
    try {
      await chimeClient.alive(_config);
      addLog(
        LogLevel.success,
        'Chime 探活成功',
        ChimeClient.aliveUrl(_config.chimeEndpoint),
      );
      return true;
    } on ChimeException catch (error) {
      addLog(LogLevel.error, 'Chime 探活失败', error.message);
      return false;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Chime 探活异常', '$error');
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
      addLog(LogLevel.warning, 'Chime 查询跳过', '请填写 QR Code / 访问码');
      notifyListeners();
      return null;
    }
    _busyChime = true;
    _busyLabel = 'Chime 查询用户…';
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
        'Chime 查询成功',
        'userID=${result.userId} · errorID=${result.errorId} · key=${result.key}',
      );
      if (result.verified) {
        addLog(LogLevel.success, 'Chime Salt 校验通过', 'SHA-256 签名与响应 key 一致');
      } else {
        addLog(
          LogLevel.warning,
          'Chime Salt 校验未通过',
          _config.chimeSalt.isEmpty
              ? 'Chime Salt 为空，仅展示响应 key'
              : '响应 key 与本地计算不一致（期望 ${result.expectedKey}）',
        );
      }
      return result;
    } on ChimeException catch (error) {
      addLog(
        LogLevel.error,
        'Chime 查询失败',
        '${error.message}${error.details == null ? '' : ' · ${error.details}'}',
      );
      return null;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Chime 查询异常', '$error');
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
      '已填入 Chime 账号',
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

  /// 按 amdaemon 的 DLI 流程自动获取 OPT 下载地址并解包。
  Future<OptOperationResult?> downloadOptFromDelivery() {
    return _runOpt(() async {
      final urls = await optDeliveryClient.fetchOptionUrls(
        _config,
        onProgress: _onOptProgress,
      );
      if (urls.isEmpty) {
        throw const OptDeliveryException('没有找到 OPT 下载地址');
      }
      _onOptProgress('下载 OPT', 0, null);
      return optService.downloadAndUnpack(
        urls.first.toString(),
        onProgress: _onOptProgress,
      );
    });
  }

  /// 将 OPT 解包得到的 mapping 合并并持久化到 Ichino Mapping。
  Future<bool> importOptMapping(A000Mapping mapping) async {
    if (mapping.isEmpty) return false;
    try {
      await mappingRepository.importMapping(mapping);
      _mapping = await mappingRepository.loadActive();
      addLog(
        LogLevel.success,
        'Ichino Mapping 已更新',
        describeOptMapping(mapping),
      );
      notifyListeners();
      return true;
    } on Object catch (error) {
      addLog(LogLevel.error, 'Ichino Mapping 更新失败', '$error');
      notifyListeners();
      return false;
    }
  }

  Future<OptOperationResult?> _runOpt(
    Future<OptOperationResult> Function() action,
  ) async {
    if (_busyOpt) return null;
    _busyOpt = true;
    _optPhase = '准备中';
    _optCurrent = 0;
    _optTotal = null;
    _busyLabel = 'OPT 下载与解包…';
    notifyListeners();
    try {
      final result = await action();
      _lastOpt = result;
      addLog(
        LogLevel.success,
        'OPT 解包完成',
        'code=${result.header.optionCode} · ${result.fileCount} 个文件 · ${result.totalBytes} 字节 → ${result.outputPath}',
      );
      return result;
    } on OptDeliveryException catch (error) {
      addLog(LogLevel.error, 'OPT 下载失败', error.message);
      return null;
    } on OptFormatException catch (error) {
      addLog(LogLevel.error, 'OPT 处理失败', error.message);
      return null;
    } on Object catch (error) {
      addLog(LogLevel.error, 'OPT 处理异常', '$error');
      return null;
    } finally {
      _busyOpt = false;
      _busyLabel = null;
      _optPhase = '';
      notifyListeners();
    }
  }
}
