import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_miuix/miuix.dart';

import '../models/app_config.dart';
import '../models/log_entry.dart';
import '../state/app_controller.dart';
import '../theme/ichino_theme.dart';
import '../widgets/ichino_widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const List<(String, Color)> _themePresets = <(String, Color)>[
    ('蓝色', Color(0xFF1F4BFF)),
    ('青色', Color(0xFF0097A7)),
    ('绿色', Color(0xFF19A974)),
    ('紫色', Color(0xFF7C4DFF)),
    ('玫红', Color(0xFFE91E63)),
    ('橙色', Color(0xFFFF6D00)),
    ('金色', Color(0xFFC79A00)),
    ('灰色', Color(0xFF546E7A)),
  ];

  final Map<String, TextEditingController> _edit =
      <String, TextEditingController>{};
  final _stylePickerKey = GlobalKey();
  late String _themeMode;
  late String _themeColor;
  late String _uiStyle;
  Color? _monetAccent;
  bool _obscureKey = true;
  bool _obscureIv = true;
  Timer? _autoSaveTimer;
  bool _autoSavePending = false;

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _loadFromConfig();
    _loadMonetColor();
  }

  Future<void> _loadMonetColor() async {
    final accent = await IchinoTheme.systemAccentColor();
    if (!mounted) return;
    setState(() => _monetAccent = accent);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    if (_autoSavePending) {
      _autoSavePending = false;
      unawaited(controller.updateConfig(_collect()));
    }
    for (final controller in _edit.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _put(String key, String value) {
    _edit[key] = TextEditingController(text: value);
  }

  void _loadFromConfig() {
    for (final controller in _edit.values) {
      controller.dispose();
    }
    _edit.clear();
    final config = controller.config;
    _put('server', config.serverBaseUrl);
    _put('aesKey', config.aesKey);
    _put('aesIv', config.aesIv);
    _put('obf', config.obfuscateParam);
    _put('header', config.httpHeaderEncryption);
    _put('regionId', config.regionId.toString());
    _put('regionName', config.regionName);
    _put('placeId', config.placeId.toString());
    _put('placeName', config.placeName);
    _put('poUrl', config.powerOnUrl);
    _put('poGame', config.powerOnGameId);
    _put('poVer', config.powerOnVersion);
    _put('poSerial', config.powerOnSerial);
    _put(
      'poKeyChipId',
      config.powerOnKeyChipId.isNotEmpty
          ? config.powerOnKeyChipId
          : config.clientId,
    );
    _put('poFormat', config.powerOnFormatVersion.toString());
    _put('poFirm', config.powerOnFirmVersion);
    _put('poBoot', config.powerOnBootVersion);
    _put('poIp', config.powerOnIp);
    _put('chimeEndpoint', config.chimeEndpoint);
    _put('chimeSalt', config.chimeSalt);
    _themeMode = config.themeMode;
    _themeColor = config.themeColor;
    _uiStyle = config.uiStyle;
  }

  void _reload() {
    setState(_loadFromConfig);
  }

  AppConfig _collect() {
    int number(String key) => int.tryParse(_edit[key]!.text.trim()) ?? 0;
    final keyChipId = _edit['poKeyChipId']!.text.trim();

    return AppConfig(
      serverBaseUrl: _edit['server']!.text.trim(),
      aesKey: _edit['aesKey']!.text,
      aesIv: _edit['aesIv']!.text,
      obfuscateParam: _edit['obf']!.text.trim(),
      httpHeaderEncryption: _edit['header']!.text.trim(),
      userId: controller.config.userId,
      accessCode: controller.config.accessCode,
      clientId: keyChipId,
      regionId: number('regionId'),
      regionName: _edit['regionName']!.text.trim(),
      placeId: number('placeId'),
      placeName: _edit['placeName']!.text.trim(),
      token: controller.config.token,
      powerOnUrl: _edit['poUrl']!.text.trim(),
      powerOnGameId: _edit['poGame']!.text.trim(),
      powerOnVersion: _edit['poVer']!.text.trim(),
      powerOnSerial: _edit['poSerial']!.text.trim(),
      powerOnKeyChipId: keyChipId,
      powerOnFormatVersion: number('poFormat'),
      powerOnFirmVersion: _edit['poFirm']!.text.trim(),
      powerOnBootVersion: _edit['poBoot']!.text.trim(),
      powerOnIp: _edit['poIp']!.text.trim(),
      chimeEndpoint: _edit['chimeEndpoint']!.text.trim(),
      chimeSalt: _edit['chimeSalt']!.text.trim(),
      themeMode: _themeMode,
      themeColor: _themeColor,
      uiStyle: _uiStyle,
    );
  }

  void _scheduleAutoSave() {
    _autoSavePending = true;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 250), () {
      _autoSaveTimer = null;
      _flushAutoSave();
    });
  }

  void _flushAutoSave() {
    if (!_autoSavePending) return;
    _autoSavePending = false;
    unawaited(controller.updateConfig(_collect()));
  }

  Future<void> _fetchPowerOn() async {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
    _autoSavePending = false;
    await controller.updateConfig(_collect());
    if (!mounted) return;
    final result = await controller.powerOnFetch();
    if (!mounted) return;
    if (result == null) {
      _reload();
      showIchinoSnack(
        context,
        controller.logs.first.message,
        error: controller.logs.first.level == LogLevel.error,
      );
      return;
    }
    final region = result.regionName.isEmpty ? '（未返回）' : result.regionName;
    final place = result.placeName.isEmpty ? '（未返回）' : result.placeName;
    final confirmed = await showIchinoConfirm(
      context,
      title: '使用 PowerOn 返回的内容作为新配置？',
      body:
          '地区：$region\n'
          '店铺：$place\n\n'
          '确认后会更新地区、店铺、clientId 与 token；服务器地址保持不变。',
      confirmLabel: '使用返回数据',
    );
    if (!mounted) return;
    if (!confirmed) {
      _reload();
      showIchinoSnack(context, '已保留当前配置');
      return;
    }
    final applied = await controller.applyPowerOnResult(result);
    if (!mounted) return;
    _reload();
    showIchinoSnack(
      context,
      applied ? '已应用 PowerOn 返回配置' : controller.logs.first.message,
      error: !applied,
    );
  }

  Future<void> _exportLegacyConfig() async {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
    _autoSavePending = false;
    await controller.updateConfig(_collect());
    if (!mounted) return;
    if (!controller.config.hasConnectionInfo) {
      showIchinoSnack(context, '当前没有可导出的连接配置', error: true);
      return;
    }
    await Clipboard.setData(
      ClipboardData(text: controller.config.toLegacyBase64()),
    );
    if (!mounted) return;
    showIchinoSnack(context, '配置已复制到剪贴板（Base64）');
  }

  Future<void> _importLegacyConfig() async {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
    _autoSavePending = false;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      showIchinoSnack(context, '剪贴板为空，请先复制导出的配置', error: true);
      return;
    }
    final ok = await controller.importConfigText(text);
    if (!mounted) return;
    if (ok) {
      _reload();
      showIchinoSnack(context, '配置已导入');
    } else {
      showIchinoSnack(context, controller.logs.first.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monetSelected = _themeColor == AppConfig.systemThemeColor;
    final themePreviewColor = monetSelected
        ? (_monetAccent ?? IchinoTheme.defaultSeed)
        : IchinoTheme.colorFromHex(_themeColor);
    final themeColorLabel = monetSelected ? '跟随系统' : _themeColor;
    return PageFrame(
      children: <Widget>[
        _section(
          context,
          icon: Icons.hub_rounded,
          title: '服务器与传输加密',
          children: <Widget>[
            _field(
              'server',
              '服务器端点（Base URL）',
              helper: '示例：http://127.0.0.1:8080/Maimai2Servlet/',
            ),
            _field(
              'aesKey',
              'AES Key（UTF-8，需 32 字节）',
              secret: true,
              obscure: _obscureKey,
              onToggle: () => setState(() => _obscureKey = !_obscureKey),
            ),
            _field(
              'aesIv',
              'AES IV（UTF-8，需 16 字节）',
              secret: true,
              obscure: _obscureIv,
              onToggle: () => setState(() => _obscureIv = !_obscureIv),
            ),
            _field('obf', 'ObfuscateParam'),
            _field('header', 'DefaultHttpHeaderEncryption'),
          ],
        ),
        const SizedBox(height: 18),
        _section(
          context,
          icon: Icons.badge_rounded,
          title: '机台与地区',
          children: <Widget>[
            _field('regionId', 'regionId', keyboard: TextInputType.number),
            _field('regionName', 'regionName'),
            _field('placeId', 'placeId', keyboard: TextInputType.number),
            _field('placeName', 'placeName'),
          ],
        ),
        const SizedBox(height: 18),
        _section(
          context,
          icon: Icons.rocket_launch_rounded,
          title: 'PowerOn 地区信息',
          children: <Widget>[
            _field('poUrl', 'PowerOn 端点'),
            _field('poGame', 'title_id'),
            _field('poVer', 'title_ver'),
            _field('poKeyChipId', 'KeyChipID'),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: controller.busyPowerOn ? null : _fetchPowerOn,
                icon: controller.busyPowerOn
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.colorScheme.onPrimary,
                        ),
                      )
                    : const IchinoIcon(Icons.rocket_launch_rounded, size: 18),
                label: Text(
                  controller.busyPowerOn ? 'PowerOn 请求中…' : '获取 PowerOn',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _section(
          context,
          icon: Icons.palette_rounded,
          title: '外观',
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('界面风格', style: theme.textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  key: _stylePickerKey,
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    _uiStyleChip(
                      'Google Era',
                      AppConfig.defaultUiStyle,
                      Icons.widgets_rounded,
                    ),
                    _uiStyleChip('MiuiX', 'miuix', Icons.auto_awesome_rounded),
                  ],
                ),
                const SizedBox(height: 16),
                Text('主题模式', style: theme.textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    _themeChip('跟随系统', 'system', Icons.brightness_auto_rounded),
                    _themeChip('浅色', 'light', Icons.light_mode_rounded),
                    _themeChip('深色', 'dark', Icons.dark_mode_rounded),
                  ],
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text('主题色', style: theme.textTheme.labelMedium),
                    const SizedBox(width: 10),
                    IchinoIcon(
                      Icons.circle,
                      size: 12,
                      color: themePreviewColor,
                      filled: true,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        themeColorLabel,
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: _pickCustomThemeColor,
                      icon: const IchinoIcon(Icons.colorize_rounded, size: 16),
                      label: const Text('自定义'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (_monetAccent != null)
                      ChoiceChip(
                        avatar: IchinoIcon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: _monetAccent,
                        ),
                        label: const Text('跟随系统配色'),
                        selected: monetSelected,
                        onSelected: (_) => _applySystemThemeColor(),
                      ),
                    ..._themePresets.map(
                      (preset) => _themeColorSwatch(preset.$1, preset.$2),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '主题色同时用于 Google Era 与 MiuiX。',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 14,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Text(
                '连接指纹变化时，Ichino 会结束本机会话并要求重新登录；不会自动发送退出请求。',
                style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
              ),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: controller.busyLogin || controller.busyLogout
                      ? null
                      : _importLegacyConfig,
                  icon: const IchinoIcon(
                    Icons.content_paste_go_rounded,
                    size: 18,
                  ),
                  label: const Text('导入配置'),
                ),
                OutlinedButton.icon(
                  onPressed: controller.busyLogin || controller.busyLogout
                      ? null
                      : _exportLegacyConfig,
                  icon: const IchinoIcon(Icons.upload_rounded, size: 18),
                  label: const Text('导出配置'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _applyUiStyle(String value) async {
    final next = AppConfig.normalizeUiStyle(value, fallback: _uiStyle);
    if (_uiStyle == next) return;
    setState(() => _uiStyle = next);
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
    _autoSavePending = false;
    await controller.updateConfig(_collect());

    // 侧栏宽度变化时，上方的表单可能从双列变成单列。
    await WidgetsBinding.instance.endOfFrame;
    final picker = _stylePickerKey.currentContext;
    if (picker != null && picker.mounted) {
      await Scrollable.ensureVisible(
        picker,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    }
  }

  Widget _uiStyleChip(String label, String value, IconData icon) {
    return ChoiceChip(
      selected: _uiStyle == value,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IchinoIcon(icon, size: 16),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
      onSelected: (_) => _applyUiStyle(value),
    );
  }

  Widget _themeChip(String label, String value, IconData icon) {
    final selected = _themeMode == value;
    return ChoiceChip(
      selected: selected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IchinoIcon(icon, size: 16),
          const SizedBox(width: 6),
          Text(label),
        ],
      ),
      onSelected: (_) {
        setState(() => _themeMode = value);
        _scheduleAutoSave();
      },
    );
  }

  void _applyThemeColor(Color color) {
    final next = IchinoTheme.colorToHex(color);
    if (_themeColor == next) return;
    setState(() => _themeColor = next);
    _scheduleAutoSave();
  }

  void _applySystemThemeColor() {
    if (_monetAccent == null) return;
    if (_themeColor == AppConfig.systemThemeColor) return;
    setState(() => _themeColor = AppConfig.systemThemeColor);
    _scheduleAutoSave();
  }

  Future<void> _pickCustomThemeColor() async {
    var draft = IchinoTheme.colorFromHex(_themeColor);
    final picked = await showDialog<Color>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final theme = Theme.of(context);
            final color = draft;
            return AlertDialog(
              title: const Text('自定义主题色'),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            IchinoTheme.colorToHex(color),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      MiuixColorPicker(
                        color: color,
                        onColorChanged: (next) {
                          setDialogState(() => draft = next);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(draft),
                  child: const Text('应用'),
                ),
              ],
            );
          },
        );
      },
    );
    if (picked != null && mounted) {
      _applyThemeColor(picked);
    }
  }

  Widget _themeColorSwatch(String label, Color color) {
    final theme = Theme.of(context);
    final current = IchinoTheme.colorFromHex(_themeColor);
    final selected = current.toARGB32() == color.toARGB32();
    final checkColor = color.computeLuminance() > 0.55
        ? Colors.black
        : Colors.white;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () => _applyThemeColor(color),
          customBorder: const CircleBorder(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.65),
                width: selected ? 3 : 1,
              ),
            ),
            child: selected
                ? IchinoIcon(Icons.check_rounded, size: 18, color: checkColor)
                : null,
          ),
        ),
      ),
    );
  }

  Widget _section(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<Widget> children,
    Widget? trailing,
  }) {
    final theme = Theme.of(context);
    return ExpressiveCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IconBadge(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SizedBox(height: 5),
                    Text(title, style: theme.textTheme.titleLarge),
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 10),
                trailing,
              ],
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 700 ? 2 : 1;
              const gap = 14.0;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: children
                    .map((child) => SizedBox(width: width, child: child))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _field(
    String key,
    String label, {
    String? helper,
    TextInputType? keyboard,
    bool secret = false,
    bool obscure = false,
    VoidCallback? onToggle,
  }) {
    final controller = _edit[key]!;
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      onChanged: (_) => _scheduleAutoSave(),
      obscureText: secret && obscure,
      enableSuggestions: !secret,
      autocorrect: false,
      style: secret
          ? const TextStyle(fontFamily: 'monospace', fontSize: 13)
          : null,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
        suffixIcon: secret && onToggle != null
            ? IconButton(
                tooltip: obscure ? '显示' : '隐藏',
                onPressed: onToggle,
                icon: IchinoIcon(
                  obscure
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                ),
              )
            : null,
      ),
    );
  }
}
