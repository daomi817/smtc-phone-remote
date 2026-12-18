import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'lan_discovery.dart';
import 'app_theme.dart';

const String defaultBaseUrl = '';
const String prefsBaseUrl = 'music_remote_base_url';
const String prefsToken = 'music_remote_token';
const String prefsPlayer = 'music_remote_player';

const Map<String, String> playerLogos = {
  'kugou': 'assets/logos/kugou.png',
  'qq': 'assets/logos/qqmusic.png',
  'netease': 'assets/logos/netease.png',
};

const Map<String, String> statusLabels = {
  'playing': '正在播放',
  'paused': '已暂停',
  'stopped': '已停止',
  'opened': '已就绪',
  'changing': '切换中',
  'closed': '未连接',
  'unknown': '状态未知',
  'disconnected': '未连接',
};

enum _MessageTone { info, loading, success, error }

class _AppBackground extends StatelessWidget {
  const _AppBackground({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.background, palette.backgroundEnd],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -170,
            right: -150,
            child: _Glow(
              size: 380,
              color: palette.accent.withValues(alpha: 0.24),
            ),
          ),
          Positioned(
            bottom: -190,
            left: -170,
            child: _Glow(
              size: 420,
              color: palette.accentStrong.withValues(alpha: 0.16),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

BoxDecoration _panelDecoration(
  AppPalette palette, {
  Color? color,
  Border? border,
}) {
  return BoxDecoration(
    color: color ?? palette.surface,
    borderRadius: BorderRadius.circular(26),
    border: border ?? Border.all(color: palette.border),
  );
}

typedef DiscoverServers = Future<List<DiscoveredServer>> Function();
typedef ProbeServer = Future<bool> Function(String baseUrl);

Future<bool> defaultProbeServer(String baseUrl) async {
  try {
    final response = await http
        .get(Uri.parse('$baseUrl/api/health'))
        .timeout(const Duration(seconds: 1));
    return response.statusCode == 200;
  } catch (_) {
    return false;
  }
}

const String prefsThemeMode = 'music_remote_theme_mode';

ThemeMode _themeModeFromName(String? name) {
  return name == ThemeMode.dark.name ? ThemeMode.dark : ThemeMode.light;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  var initialThemeMode = ThemeMode.light;
  try {
    final prefs = await SharedPreferences.getInstance();
    initialThemeMode = _themeModeFromName(prefs.getString(prefsThemeMode));
  } catch (_) {
    // Keep the light theme if preferences are temporarily unavailable.
  }
  runApp(MusicRemoteApp(initialThemeMode: initialThemeMode));
}

class MusicRemoteApp extends StatefulWidget {
  const MusicRemoteApp({
    super.key,
    this.initialThemeMode = ThemeMode.light,
    this.httpClient,
    this.discoverServers = LanDiscovery.discover,
    this.probeServer = defaultProbeServer,
  });

  final ThemeMode initialThemeMode;
  final http.Client? httpClient;
  final DiscoverServers discoverServers;
  final ProbeServer probeServer;

  @override
  State<MusicRemoteApp> createState() => _MusicRemoteAppState();
}

class _MusicRemoteAppState extends State<MusicRemoteApp> {
  late ThemeMode _themeMode = widget.initialThemeMode == ThemeMode.dark
      ? ThemeMode.dark
      : ThemeMode.light;

  void _changeThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    setState(() => _themeMode = mode);
    unawaited(_saveThemeMode(mode));
  }

  Future<void> _saveThemeMode(ThemeMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsThemeMode, mode.name);
    } catch (_) {
      // The selected mode still applies for this session.
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '音乐遥控器',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme(Brightness.light),
      darkTheme: AppTheme.theme(Brightness.dark),
      themeMode: _themeMode,
      builder: (context, child) {
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.overlayStyle(context),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: RemoteHome(
        httpClient: widget.httpClient,
        discoverServers: widget.discoverServers,
        probeServer: widget.probeServer,
        themeMode: _themeMode,
        onThemeModeChanged: _changeThemeMode,
      ),
    );
  }
}

class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle({required this.mode, required this.onChanged});

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = mode == ThemeMode.dark;
    return IconButton(
      key: const ValueKey('theme-toggle'),
      tooltip: dark ? '切换到浅色' : '切换到深色',
      onPressed: () => onChanged(dark ? ThemeMode.light : ThemeMode.dark),
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    );
  }
}

class RemoteHome extends StatefulWidget {
  const RemoteHome({
    super.key,
    required this.discoverServers,
    required this.probeServer,
    required this.themeMode,
    required this.onThemeModeChanged,
    this.httpClient,
  });

  final http.Client? httpClient;

  final DiscoverServers discoverServers;
  final ProbeServer probeServer;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<RemoteHome> createState() => _RemoteHomeState();
}

class _RemoteHomeState extends State<RemoteHome> {
  late final http.Client _client = widget.httpClient ?? http.Client();
  late final bool _ownsClient = widget.httpClient == null;
  final TextEditingController _codeController = TextEditingController();
  String _baseUrl = defaultBaseUrl;
  String _deviceName = '';
  List<DiscoveredServer> _devices = const [];

  SharedPreferences? _prefs;
  String? _token;
  String? _selectedPlayer;
  Map<String, dynamic>? _status;
  String _message = '';
  _MessageTone _messageTone = _MessageTone.info;
  String? _codeError;
  bool _loading = true;
  bool _busy = false;
  bool _switchingPlayer = false;
  bool _networkError = false;
  bool _discovering = false;
  String _discoveryMessage = '';
  int _pairRequestId = 0;
  final Set<String> _pendingActions = <String>{};
  final Map<String, int> _lastActionAt = <String, int>{};
  Timer? _pollTimer;

  void _setMessage(String text, [_MessageTone tone = _MessageTone.info]) {
    _message = text;
    _messageTone = tone;
  }

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _codeController.dispose();
    if (_ownsClient) _client.close();
    super.dispose();
  }

  void _safeSetState(VoidCallback callback) {
    if (mounted) setState(callback);
  }

  List<dynamic> get _players {
    final players = _status?['players'];
    return players is List ? players : const [];
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
      final baseUrl = prefs.getString(prefsBaseUrl) ?? defaultBaseUrl;
      _baseUrl = _normalizeUrl(baseUrl);
      _token = prefs.getString(prefsToken);
      _selectedPlayer = prefs.getString(prefsPlayer);
    } catch (_) {
      _setMessage('无法读取本地设置，本次连接不会被保存。', _MessageTone.info);
    }
    _safeSetState(() => _loading = false);
    if (_token != null && _baseUrl.isNotEmpty) {
      _startPolling();
      unawaited(_refreshStatus());
    }
    if (_baseUrl.isNotEmpty) {
      final name = await _fetchDeviceName(_baseUrl);
      if (name != null && mounted) _safeSetState(() => _deviceName = name);
    }
    await _discoverServer();
  }

  Future<String?> _fetchDeviceName(String url) async {
    try {
      final response = await _client
          .get(Uri.parse('$url/api/health'))
          .timeout(const Duration(seconds: 1));
      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final name = data['name'];
      return name is String && name.isNotEmpty ? name : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _discoverServer() async {
    if (_discovering) return;
    _safeSetState(() {
      _discovering = true;
      _discoveryMessage = '正在查找电脑...';
    });

    try {
      final devices = await widget.discoverServers();
      if (!mounted) return;
      _safeSetState(() => _devices = devices);
      if (devices.isEmpty) {
        _safeSetState(() {
          _discoveryMessage = _baseUrl.isEmpty
              ? '未找到电脑，请确认电脑端服务已启动。'
              : '未找到新电脑，仍使用上次连接的设备。';
        });
        return;
      }

      final savedUrl = _baseUrl;
      final hasSaved = savedUrl.isNotEmpty;
      final preferred = devices
          .where((device) => _normalizeUrl(device.url) == savedUrl)
          .toList();
      final ordered = <DiscoveredServer>[
        ...preferred,
        ...devices.where((device) => _normalizeUrl(device.url) != savedUrl),
      ];

      for (final device in ordered) {
        final normalized = _normalizeUrl(device.url);
        final isSaved = hasSaved && normalized == savedUrl;
        // Never silently abandon a paired computer for another discovered one.
        if (_token != null && hasSaved && !isSaved) continue;
        if (await widget.probeServer(device.url)) {
          if (!mounted) return;
          final changed = normalized != savedUrl;
          final name = device.name.isNotEmpty
              ? device.name
              : (await _fetchDeviceName(device.url) ?? '电脑');
          _baseUrl = normalized;
          await _prefs?.setString(prefsBaseUrl, _baseUrl);
          _safeSetState(() {
            _deviceName = name;
            _discoveryMessage = '已发现电脑：$name';
            if (changed && _token != null) {
              _setMessage(
                '已切换到新发现的电脑，正在重新连接...',
                _MessageTone.info,
              );
            }
          });
          if (_token != null && changed) {
            _stopPolling();
            _startPolling();
            await _refreshStatus();
          }
          return;
        }
      }

      if (_token != null && hasSaved && preferred.isEmpty) {
        _safeSetState(() => _discoveryMessage = '发现其他电脑，已保持上次连接的设备。');
        return;
      }
      _safeSetState(() => _discoveryMessage = '发现电脑但连接失败，请检查防火墙。');
    } catch (_) {
      _safeSetState(() => _discoveryMessage = '查找失败，请确认电脑端服务已启动。');
    } finally {
      _safeSetState(() => _discovering = false);
    }
  }

  Future<void> _selectDevice(DiscoveredServer device) async {
    final url = _normalizeUrl(device.url);
    if (url == _baseUrl) return;
    _stopPolling();
    _baseUrl = url;
    _deviceName = device.name.isNotEmpty ? device.name : '电脑';
    _token = null;
    _status = null;
    await _prefs?.setString(prefsBaseUrl, url);
    await _prefs?.remove(prefsToken);
    _safeSetState(() {
      _codeError = null;
      _setMessage('已选择 $_deviceName，请输入配对码。', _MessageTone.info);
    });
  }

  static String _normalizeUrl(String value) {
    var url = value.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }
    return url;
  }

  static String _friendlyError(Object error) {
    final text = error.toString();
    if (text.contains('TimeoutException')) {
      return '连接电脑超时，请稍后重试。';
    }
    if (text.contains('SocketException') || text.contains('ClientException')) {
      return '无法连接电脑，请检查地址、网络和防火墙。';
    }
    return '请求失败，请稍后重试。';
  }

  Map<String, String> _headers() {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Future<http.Response> _get(String path) {
    return _client
        .get(Uri.parse('$_baseUrl$path'), headers: _headers())
        .timeout(const Duration(seconds: 5));
  }

  Future<http.Response> _post(String path, Map<String, dynamic> body) {
    return _client
        .post(
          Uri.parse('$_baseUrl$path'),
          headers: _headers(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 5));
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_token != null) _refreshStatus();
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _handleUnauthorized() {
    _stopPolling();
    _token = null;
    _status = null;
    _networkError = false;
    _prefs?.remove(prefsToken);
    _safeSetState(() {
      _codeError = null;
      _setMessage('配对已失效，请重新输入电脑端配对码。', _MessageTone.error);
    });
  }

  Future<void> _pair() async {
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _safeSetState(() {
        _codeError = '请输入 6 位数字配对码。';
        _setMessage('', _MessageTone.info);
      });
      return;
    }
    if (_baseUrl.isEmpty) {
      _safeSetState(
        () => _setMessage('请先查找并选择要连接的电脑。', _MessageTone.error),
      );
      return;
    }

    final url = _baseUrl;
    await _prefs?.setString(prefsBaseUrl, url);
    final requestId = ++_pairRequestId;
    _safeSetState(() {
      _busy = true;
      _codeError = null;
      _setMessage('正在连接...', _MessageTone.loading);
    });

    try {
      final response = await _client
          .post(
            Uri.parse('$url/api/pair'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'code': code}),
          )
          .timeout(const Duration(seconds: 5));
      if (!mounted || requestId != _pairRequestId) return;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200 && data['token'] is String) {
        _token = data['token'] as String;
        await _prefs?.setString(prefsToken, _token!);
        if (!mounted || requestId != _pairRequestId) return;
        _safeSetState(() {
          _setMessage('', _MessageTone.info);
          _networkError = false;
        });
        _startPolling();
        await _refreshStatus();
      } else {
        _safeSetState(() {
          _setMessage(
            '${data['message'] ?? '配对失败，请核对配对码。'}',
            _MessageTone.error,
          );
        });
      }
    } catch (error) {
      if (!mounted || requestId != _pairRequestId) return;
      _safeSetState(() => _setMessage(_friendlyError(error), _MessageTone.error));
    } finally {
      if (mounted && requestId == _pairRequestId) {
        _safeSetState(() => _busy = false);
      }
    }
  }

  void _cancelPair() {
    if (!_busy) return;
    _pairRequestId += 1;
    _safeSetState(() {
      _busy = false;
      _setMessage('已取消连接。', _MessageTone.info);
    });
  }

  Future<void> _refreshStatus() async {
    if (_token == null) return;
    final suffix = _selectedPlayer != null
        ? '?player=${Uri.encodeComponent(_selectedPlayer!)}'
        : '';

    try {
      final response = await _get('/api/status$suffix');
      if (!mounted) return;
      if (response.statusCode == 401) {
        _handleUnauthorized();
        return;
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final selected = data['selected_player'];
      if (selected is String && selected.isNotEmpty) {
        _selectedPlayer = selected;
        await _prefs?.setString(prefsPlayer, selected);
      }
      if (!mounted) return;
      _safeSetState(() {
        _status = data;
        _networkError = false;
        _setMessage('${data['message'] ?? ''}', _MessageTone.info);
      });
    } catch (error) {
      if (!mounted) return;
      _safeSetState(() {
        _status = null;
        _networkError = true;
        _setMessage(_friendlyError(error), _MessageTone.error);
      });
    }
  }

  Future<void> _selectPlayer(String playerId) async {
    if (playerId == _selectedPlayer || _busy || _switchingPlayer) return;
    final previous = _selectedPlayer;
    HapticFeedback.selectionClick();
    _safeSetState(() {
      _selectedPlayer = playerId;
      _switchingPlayer = true;
    });
    await _prefs?.setString(prefsPlayer, playerId);
    await _refreshStatus();
    if (!mounted) return;
    if (_token != null && _networkError) {
      _selectedPlayer = previous;
      if (previous != null) {
        await _prefs?.setString(prefsPlayer, previous);
      } else {
        await _prefs?.remove(prefsPlayer);
      }
    }
    _safeSetState(() => _switchingPlayer = false);
  }

  Future<void> _control(String action) async {
    if (_token == null || _pendingActions.contains(action)) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - (_lastActionAt[action] ?? 0) < 350) return;
    _lastActionAt[action] = now;
    HapticFeedback.selectionClick();
    _safeSetState(() => _pendingActions.add(action));

    try {
      final response = await _post('/api/control', {
        'action': action,
        if (_selectedPlayer != null) 'player': _selectedPlayer,
      });
      if (!mounted) return;
      if (response.statusCode == 401) {
        _handleUnauthorized();
        return;
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final ok = data['ok'] == true;
      _safeSetState(() {
        _setMessage(
          '${data['message'] ?? ''}',
          ok ? _MessageTone.info : _MessageTone.error,
        );
      });
      if (ok) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
        await _refreshStatus();
      }
    } catch (error) {
      if (!mounted) return;
      _safeSetState(() => _setMessage(_friendlyError(error), _MessageTone.error));
    } finally {
      if (mounted) _safeSetState(() => _pendingActions.remove(action));
    }
  }

  Future<void> _confirmReconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('重新配对？'),
          content: const Text('将断开当前电脑，需要重新输入电脑端显示的 6 位配对码。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('重新配对'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) _reconnect();
  }

  Future<void> _retryDiscovery() async {
    _safeSetState(() {
      _networkError = false;
      _setMessage('', _MessageTone.info);
    });
    await _discoverServer();
    if (_token != null && mounted) await _refreshStatus();
  }

  void _reconnect() {
    _stopPolling();
    _token = null;
    _status = null;
    _networkError = false;
    _codeController.clear();
    _prefs?.remove(prefsToken);
    _safeSetState(() {
      _codeError = null;
      _setMessage('请输入电脑端显示的 6 位配对码。', _MessageTone.info);
    });
    _discoverServer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _AppBackground(
        child: SafeArea(
          bottom: false,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _token == null
              ? _buildPairView()
              : _buildRemoteView(),
        ),
      ),
    );
  }

  Widget _buildPairView() {
    final palette = AppPalette.of(context);
    final horizontalPadding = MediaQuery.sizeOf(context).width < 360
        ? 16.0
        : 24.0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        18,
        horizontalPadding,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Row(
                children: [
                  const SizedBox(width: 48),
                  const Expanded(
                    child: Center(child: _BrandLockup()),
                  ),
                  _ThemeToggle(
                    mode: widget.themeMode,
                    onChanged: widget.onThemeModeChanged,
                  ),
                ],
              ),
              const SizedBox(height: 26),
              Text(
                '音乐遥控器',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '把手机变成电脑的音乐遥控器',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: _panelDecoration(palette),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.computer_outlined,
                            color: palette.accent,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '连接电脑',
                                style: TextStyle(
                                  color: palette.text,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                '自动发现电脑后输入配对码',
                                style: TextStyle(
                                  color: palette.muted,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.accent.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: palette.accent.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              if (_discovering)
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: palette.accent,
                                  ),
                                )
                              else
                                Icon(
                                  _deviceName.isNotEmpty
                                      ? Icons.desktop_windows_outlined
                                      : Icons.wifi_find_rounded,
                                  color: _deviceName.isNotEmpty
                                      ? palette.success
                                      : palette.muted,
                                  size: 19,
                                ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  _deviceName.isNotEmpty
                                      ? _deviceName
                                      : '未找到电脑',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: _deviceName.isNotEmpty
                                        ? palette.text
                                        : palette.muted,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _discovering
                                    ? null
                                    : _discoverServer,
                                child: Text('重新查找'),
                              ),
                            ],
                          ),
                          if (_devices.length > 1) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final device in _devices)
                                  ChoiceChip(
                                    label: Text(
                                      device.name.isNotEmpty
                                          ? device.name
                                          : '电脑',
                                    ),
                                    selected: device.url == _baseUrl,
                                    onSelected: (_) => _selectDevice(device),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            _discoveryMessage,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                          if (_deviceName.isEmpty && !_discovering) ...[
                            const SizedBox(height: 8),
                            for (final step in const [
                              '双击电脑端 start.bat 启动遥控服务。',
                              '让手机与电脑连接同一 Wi-Fi 或 VPN。',
                              '如果仍找不到，检查电脑防火墙是否允许专用网络。',
                            ])
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '· $step',
                                  style: TextStyle(
                                    color: palette.muted,
                                    fontSize: 12,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _codeController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      onSubmitted: (_) {
                        if (!_busy) _pair();
                      },
                      onChanged: (_) {
                        if (_codeError != null ||
                            _messageTone == _MessageTone.error) {
                          _safeSetState(() {
                            _codeError = null;
                            if (_messageTone == _MessageTone.error) {
                              _setMessage('', _MessageTone.info);
                            }
                          });
                        }
                      },
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 7,
                        color: palette.text,
                      ),
                      decoration: InputDecoration(
                        labelText: '配对码',
                        hintText: '123456',
                        prefixIcon: const Icon(Icons.pin_outlined),
                        errorText: _codeError,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '配对码显示在电脑端控制台窗口；忘记时可运行 python server.py --print-credentials 查看。',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: (_busy || _baseUrl.isEmpty) ? null : _pair,
                        icon: _busy
                            ? SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.muted,
                                ),
                              )
                            : Icon(Icons.arrow_forward_rounded),
                        label: Text(_busy ? '正在连接...' : '连接电脑'),
                      ),
                    ),
                    if (_busy) ...[
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: _cancelPair,
                        child: const Text('取消连接'),
                      ),
                    ],
                    if (_message.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _PairMessage(message: _message, tone: _messageTone),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _SupportChip(playerId: 'kugou', label: '酷狗音乐'),
                  _SupportChip(playerId: 'qq', label: 'QQ 音乐'),
                  _SupportChip(playerId: 'netease', label: '网易云音乐'),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.wifi_tethering_rounded,
                    color: palette.muted,
                    size: 16,
                  ),
                  SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      '同一局域网或 VPN 组网后即可使用',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.muted, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRemoteView() {
    final palette = AppPalette.of(context);
    final horizontalPadding = MediaQuery.sizeOf(context).width < 360
        ? 16.0
        : 20.0;
    final status = _status;
    final players = _players;
    final available = status?['available'] as bool? ?? false;
    final state = status?['status'] as String?;
    final playing = state == 'playing';
    final unknown = state == 'unknown';
    final statusLoading = status == null && !_networkError;
    final hasControls = available && status != null;
    final canPrevious = status?['can_previous'] as bool? ?? false;
    final canNext = status?['can_next'] as bool? ?? false;
    final canToggle = playing
        ? (status?['can_pause'] as bool? ?? false)
        : (status?['can_play'] as bool? ?? false);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final playerRailHeight =
        86.0 + (textScale - 1).clamp(0.0, 1.0).toDouble() * 40;
    final connectionLabel = _networkError
        ? '连接异常'
        : statusLoading
        ? '正在连接'
        : available
        ? '已连接'
        : '等待播放器';
    final dotColor = _networkError
        ? palette.danger
        : statusLoading
        ? palette.muted
        : available
        ? palette.success
        : palette.accent;
    final stateLabel = unknown
        ? '媒体键模式'
        : (state != null && state != 'unknown' && statusLabels[state] != null)
        ? statusLabels[state]!
        : (playing ? '正在播放' : '已暂停');

    return Column(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontalPadding, 10, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '音乐遥控',
                          style: TextStyle(
                            color: palette.text,
                            fontSize: 25,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: dotColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                _deviceName.isEmpty
                                    ? connectionLabel
                                    : '$connectionLabel · $_deviceName',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.muted,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _ThemeToggle(
                    mode: widget.themeMode,
                    onChanged: widget.onThemeModeChanged,
                  ),
                  IconButton(
                    tooltip: '重新配对',
                    onPressed: _confirmReconnect,
                    icon: const Icon(Icons.sync_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8,
              horizontalPadding,
              18 + (hasControls ? 0 : MediaQuery.paddingOf(context).bottom),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (players.isNotEmpty) ...[
                      Row(
                        children: [
                          Text(
                            '选择播放器',
                            style: TextStyle(
                              color: palette.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          if (_switchingPlayer) ...[
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: palette.accent,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '正在切换…',
                              style: TextStyle(
                                color: palette.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: playerRailHeight,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: players.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final player =
                                players[index] as Map<String, dynamic>;
                            final id = '${player['id'] ?? ''}';
                            return _PlayerChip(
                              playerId: id,
                              name: '${player['name'] ?? ''}',
                              status: '${player['status'] ?? ''}',
                              selected: id == _selectedPlayer,
                              enabled: !_busy && !_switchingPlayer,
                              onTap: () => _selectPlayer(id),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (statusLoading)
                      const _LoadingState()
                    else if (!hasControls)
                      _networkError
                          ? _EmptyState(
                              icon: Icons.wifi_off_rounded,
                              title: '暂时无法连接电脑',
                              message: _message.isNotEmpty
                                  ? _message
                                  : '无法连接电脑，请检查网络后重试。',
                              steps: const [
                                '确认电脑端遥控服务正在运行。',
                                '确认手机与电脑处于同一可互通网络。',
                                '检查电脑防火墙是否允许专用网络访问。',
                              ],
                              actionLabel: '重试连接',
                              onRetry: _refreshStatus,
                              secondaryLabel: '重新查找电脑',
                              onSecondary: _retryDiscovery,
                            )
                          : _EmptyState(
                              icon: Icons.headphones_outlined,
                              title: '暂时没有可用播放器',
                              message:
                                  status?['message']?.toString() ??
                                  '还没有检测到播放器，请先打开播放器并播放一首歌。',
                              actionLabel: '重新检测',
                              onRetry: _refreshStatus,
                            )
                    else
                      _NowPlayingCard(
                        playerId: _selectedPlayer,
                        title: '${status['title'] ?? ''}',
                        artist: '${status['artist'] ?? ''}',
                        stateLabel: stateLabel,
                        playing: playing,
                        mediaKeyMode: unknown,
                      ),
                    if (_message.isNotEmpty && available && !statusLoading) ...[
                      const SizedBox(height: 14),
                      _StatusNotice(
                        message: _message,
                        isError: _messageTone == _MessageTone.error,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          color: palette.muted,
                          size: 15,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '仅发送播放控制，不修改电脑音量',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (hasControls)
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.surface,
              border: Border(top: BorderSide(color: palette.divider)),
            ),
            child: SafeArea(
              key: const ValueKey('transport-safe-area'),
              top: false,
              minimum: const EdgeInsets.only(bottom: 8),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _ControlButton(
                          icon: Icons.skip_previous_rounded,
                          label: '上一首',
                          enabled: canPrevious,
                          loading: _pendingActions.contains('prev'),
                          onPressed: () => _control('prev'),
                        ),
                        _ControlButton(
                          icon: playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          label: playing ? '暂停' : '播放',
                          primary: true,
                          enabled: canToggle,
                          loading: _pendingActions.contains('toggle'),
                          onPressed: () => _control('toggle'),
                        ),
                        _ControlButton(
                          icon: Icons.skip_next_rounded,
                          label: '下一首',
                          enabled: canNext,
                          loading: _pendingActions.contains('next'),
                          onPressed: () => _control('next'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PlayerLogo extends StatelessWidget {
  const _PlayerLogo(this.playerId, {this.size = 18});

  final String playerId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = playerLogos[playerId];
    if (asset == null) {
      return SizedBox(width: size, height: size);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.asset(asset, width: size, height: size, fit: BoxFit.cover),
    );
  }
}

class _BrandLockup extends StatelessWidget {
  const _BrandLockup();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: palette.brightness == Brightness.dark ? 0.34 : 0.16,
            ),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Image.asset(
          'assets/icon/app-icon-192.png',
          width: 68,
          height: 68,
          fit: BoxFit.cover,
          semanticLabel: '音乐遥控器应用图标',
        ),
      ),
    );
  }
}

class _SupportChip extends StatelessWidget {
  const _SupportChip({required this.playerId, required this.label});

  final String playerId;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: palette.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PlayerLogo(playerId, size: 18),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: palette.muted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerChip extends StatelessWidget {
  const _PlayerChip({
    required this.playerId,
    required this.name,
    required this.status,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String playerId;
  final String name;
  final String status;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final stateLabel = statusLabels[status] ?? '状态未知';
    final isPlaying = status == 'playing';
    final semanticLabel =
        '$name，$stateLabel${selected ? '，当前控制目标' : ''}';
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: semanticLabel,
      onTap: enabled ? onTap : null,
      excludeSemantics: true,
      child: SizedBox(
        width: 108,
        child: OutlinedButton(
          onPressed: enabled ? onTap : null,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(108, 84),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            side: BorderSide(
              color: selected ? palette.accent : palette.divider,
              width: selected ? 1.6 : 1,
            ),
            backgroundColor: selected
                ? palette.accent.withValues(alpha: 0.10)
                : palette.surface.withValues(alpha: 0.62),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PlayerLogo(playerId, size: 25),
              const SizedBox(height: 4),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isPlaying ? palette.success : palette.muted,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      stateLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isPlaying ? palette.success : palette.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 3),
                    Icon(
                      Icons.check_circle_rounded,
                      size: 12,
                      color: palette.accent,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NowPlayingCard extends StatelessWidget {
  const _NowPlayingCard({
    required this.playerId,
    required this.title,
    required this.artist,
    required this.stateLabel,
    required this.playing,
    required this.mediaKeyMode,
  });

  final String? playerId;
  final String title;
  final String artist;
  final String stateLabel;
  final bool playing;
  final bool mediaKeyMode;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final statusColor = playing
        ? palette.success
        : mediaKeyMode
        ? palette.accent
        : palette.muted;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: palette.brightness == Brightness.dark ? 0.30 : 0.10,
            ),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              top: -110,
              left: 30,
              right: 30,
              child: IgnorePointer(
                child: Container(
                  height: 210,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        palette.accent.withValues(alpha: 0.13),
                        palette.accent.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.center,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            playing
                                ? Icons.graphic_eq_rounded
                                : mediaKeyMode
                                ? Icons.music_note_rounded
                                : Icons.pause_circle_outline_rounded,
                            size: 16,
                            color: statusColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            stateLabel,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [palette.albumStart, palette.albumEnd],
                        ),
                        border: Border.all(
                          color: palette.accent.withValues(alpha: 0.18),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: palette.brightness == Brightness.dark
                                  ? 0.24
                                  : 0.08,
                            ),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Center(
                        child: _PlayerLogo(playerId ?? '', size: 54),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title.isEmpty ? '未获取到歌曲' : title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 28,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    artist.isEmpty ? '未知歌手' : artist,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.muted, fontSize: 14),
                  ),
                  if (mediaKeyMode) ...[
                    const SizedBox(height: 12),
                    Text(
                      '媒体键控制可用，歌曲信息可能不会同步。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onPressed,
    this.primary = false,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onPressed;
  final bool primary;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final diameter = primary ? 80.0 : 60.0;
    final active = enabled && !loading;
    return Semantics(
      button: true,
      enabled: active,
      label: loading ? '$label，正在处理' : label,
      child: Opacity(
        opacity: enabled || loading ? 1 : 0.42,
        child: Tooltip(
          message: label,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: active ? onPressed : null,
              customBorder: const CircleBorder(),
              child: Ink(
                width: diameter,
                height: diameter,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primary ? palette.accentStrong : palette.surfaceStrong,
                  border: Border.all(
                    color: primary ? Colors.transparent : palette.border,
                  ),
                  boxShadow: primary
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: palette.brightness == Brightness.dark
                                  ? 0.32
                                  : 0.14,
                            ),
                            blurRadius: 20,
                            offset: const Offset(0, 9),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: loading
                      ? SizedBox(
                          width: primary ? 28 : 22,
                          height: primary ? 28 : 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: primary
                                ? palette.accentForeground
                                : palette.text,
                          ),
                        )
                      : Icon(
                          icon,
                          size: primary ? 34 : 28,
                          color: primary
                              ? palette.accentForeground
                              : palette.text,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: _panelDecoration(
        palette,
        color: palette.surface.withValues(alpha: 0.78),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              color: palette.accent,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '正在获取播放状态…',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onRetry,
    this.steps = const [],
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onRetry;
  final List<String> steps;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: _panelDecoration(
        palette,
        color: palette.surface.withValues(alpha: 0.78),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: palette.accent.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, color: palette.accent, size: 30),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.text,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 14, height: 1.6),
          ),
          if (steps.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (var index = 0; index < steps.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${index + 1}.',
                      style: TextStyle(
                        color: palette.accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        steps[index],
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 19),
              label: Text(actionLabel),
            ),
          ),
          if (secondaryLabel != null && onSecondary != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: onSecondary,
                icon: const Icon(Icons.search_rounded, size: 18),
                label: Text(secondaryLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusNotice extends StatelessWidget {
  const _StatusNotice({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final toneColor = isError ? palette.danger : palette.accent;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: toneColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: toneColor.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            color: toneColor,
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: palette.text, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _PairMessage extends StatelessWidget {
  const _PairMessage({required this.message, required this.tone});

  final String message;
  final _MessageTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final Color toneColor;
    final Widget leading;
    switch (tone) {
      case _MessageTone.error:
        toneColor = palette.danger;
        leading = Icon(
          Icons.error_outline_rounded,
          color: toneColor,
          size: 19,
        );
      case _MessageTone.loading:
        toneColor = palette.accent;
        leading = SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2, color: toneColor),
        );
      case _MessageTone.success:
        toneColor = palette.success;
        leading = Icon(
          Icons.check_circle_outline_rounded,
          color: toneColor,
          size: 19,
        );
      case _MessageTone.info:
        toneColor = palette.accent;
        leading = Icon(
          Icons.info_outline_rounded,
          color: toneColor,
          size: 19,
        );
    }
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: toneColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: toneColor.withValues(alpha: 0.22)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: leading,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: tone == _MessageTone.error
                      ? palette.danger
                      : palette.text,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
