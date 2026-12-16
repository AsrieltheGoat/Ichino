import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_config.dart';
import '../models/log_entry.dart';
import '../state/app_controller.dart';
import '../widgets/ichino_widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final Map<String, TextEditingController> _edit =
      <String, TextEditingController>{};
  late bool _isContinue;
  late String _themeMode;
  bool _obscureKey = true;
  bool _obscureIv = true;
  Timer? _autoSaveTimer;
  bool _autoSavePending = false;

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _loadFromConfig();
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
    _put('clientId', config.clientId);
    _put('regionId', config.regionId.toString());
    _put('regionName', config.regionName);
    _put('placeId', config.placeId.toString());
    _put('placeName', config.placeName);
    _put('token', config.token);
    _put('genericFlag', config.genericFlag.toString());
    _put('poUrl', config.powerOnUrl);
    _put('poGame', config.powerOnGameId);
    _put('poVer', config.powerOnVersion);
    _put('poSerial', config.powerOnSerial);
    _put('poFormat', config.powerOnFormatVersion.toString());
    _put('poFirm', config.powerOnFirmVersion);
    _put('poBoot', config.powerOnBootVersion);
    _put('poIp', config.powerOnIp);
    _put('chimeEndpoint', config.chimeEndpoint);
    _put('chimeSalt', config.chimeSalt);
    _isContinue = config.isContinue;
    _themeMode = config.themeMode;
  }

  void _reload() {
    setState(_loadFromConfig);
  }

  AppConfig _collect() {
    int number(String key) => int.tryParse(_edit[key]!.text.trim()) ?? 0;

    return AppConfig(
      serverBaseUrl: _edit['server']!.text.trim(),
      aesKey: _edit['aesKey']!.text,
      aesIv: _edit['aesIv']!.text,
      obfuscateParam: _edit['obf']!.text.trim(),
      httpHeaderEncryption: _edit['header']!.text.trim(),
      userId: controller.config.userId,
      accessCode: controller.config.accessCode,
      clientId: _edit['clientId']!.text.trim(),
      regionId: number('regionId'),
      regionName: _edit['regionName']!.text.trim(),
      placeId: number('placeId'),
      placeName: _edit['placeName']!.text.trim(),
      token: _edit['token']!.text.trim(),
      isContinue: _isContinue,
      genericFlag: number('genericFlag'),
      powerOnUrl: _edit['poUrl']!.text.trim(),
      powerOnGameId: _edit['poGame']!.text.trim(),
      powerOnVersion: _edit['poVer']!.text.trim(),
      powerOnSerial: _edit['poSerial']!.text.trim(),
      powerOnFormatVersion: number('poFormat'),
      powerOnFirmVersion: _edit['poFirm']!.text.trim(),
      powerOnBootVersion: _edit['poBoot']!.text.trim(),
      powerOnIp: _edit['poIp']!.text.trim(),
      chimeEndpoint: _edit['chimeEndpoint']!.text.trim(),
      chimeSalt: _edit['chimeSalt']!.text.trim(),
      themeMode: _themeMode,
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
    await controller.powerOnFetch();
    if (!mounted) return;
    _reload();
    showIchinoSnack(
      context,
      controller.logs.first.message,
      error: controller.logs.first.level == LogLevel.error,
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
    final scheme = theme.colorScheme;
    return PageFrame(
      children: <Widget>[
        _section(
          context,
          icon: Icons.hub_rounded,
          title: '服务器与传输加密',
          subtitle: 'URL 会按客户端规则拼接 md5(API + "MaimaiChn" + ObfuscateParam)。',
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
            _field(
              'header',
              'DefaultHttpHeaderEncryption',
              helper: '由 Mai-Encoding 请求头发送',
            ),
          ],
        ),
        const SizedBox(height: 18),
        _section(
          context,
          icon: Icons.badge_rounded,
          title: '机台与地区',
          subtitle: 'clientId 即 Keychip 短码；地区、店铺与 token。',
          children: <Widget>[
            _field('clientId', 'clientId（Keychip 短码）'),
            _field('regionId', 'regionId', keyboard: TextInputType.number),
            _field('regionName', 'regionName'),
            _field('placeId', 'placeId', keyboard: TextInputType.number),
            _field('placeName', 'placeName'),
            _field('token', 'token', helper: '可留空；PowerOn / 退出返回的 token 会写回这里'),
            _field(
              'genericFlag',
              'genericFlag',
              keyboard: TextInputType.number,
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text('isContinue', style: theme.textTheme.titleSmall),
                ),
                Switch(
                  value: _isContinue,
                  onChanged: (value) {
                    setState(() => _isContinue = value);
                    _scheduleAutoSave();
                  },
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),
        _section(
          context,
          icon: Icons.rocket_launch_rounded,
          title: 'PowerOn 地区信息',
          subtitle: '按 eaquira 的 net/initialize 协议，按需手动请求：返回地区 id、地区名、地区信息，并使用 clientId 作为 client_id；不会随登录自动发送。',
          children: <Widget>[
            _field(
              'poUrl',
              'PowerOn 端点',
              helper: 'https://at.sys-allnet.cn/net/initialize',
            ),
            _field('poGame', 'title_id', helper: 'SDGB'),
            _field('poVer', 'title_ver'),
            const Text('client_id 使用机台设置里的 clientId'),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.tertiaryContainer,
                  foregroundColor: scheme.onTertiaryContainer,
                ),
                onPressed: controller.busyPowerOn ? null : _fetchPowerOn,
                icon: controller.busyPowerOn
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.rocket_launch_rounded, size: 18),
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
          subtitle: 'Material 3 Expressive 主题，可在浅色与深色间切换。',
          children: <Widget>[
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
                  icon: const Icon(Icons.content_paste_go_rounded, size: 18),
                  label: const Text('导入配置'),
                ),
                OutlinedButton.icon(
                  onPressed: controller.busyLogin || controller.busyLogout
                      ? null
                      : _exportLegacyConfig,
                  icon: const Icon(Icons.upload_rounded, size: 18),
                  label: const Text('导出配置'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _themeChip(String label, String value, IconData icon) {
    final selected = _themeMode == value;
    return ChoiceChip(
      selected: selected,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 16),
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

  Widget _section(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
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
                    Text(title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(subtitle, style: theme.textTheme.bodySmall),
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
                icon: Icon(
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
