import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/data/data_file_service.dart';
import '../core/notifications/notification_service.dart';
import '../core/theme/habit_colors.dart';
import '../domain/backup_rules.dart';
import '../domain/cycle.dart';
import '../domain/icon_catalog.dart';
import '../domain/models.dart';
import 'app_state.dart';

const _asset = 'assets/glisse/index.html';
const _lightBackground = Color(0xfff5f5f5);
const _darkBackground = Color(0xff000000);

/// The bundled web UI is a view of AppState. SQLite owns all mobile data.
class GlisseBridge {
  GlisseBridge(this.state, {DataFileService? files})
    : _files = files ?? DataFileService();

  final AppState state;
  final DataFileService _files;
  HabitBackup? _selectedBackup;

  Future<Map<String, dynamic>> snapshot() async {
    return {
      ...backupData(state.backup),
      'planner': state.planner,
      'capability': state.notificationCapability.name,
      'platform': 'native',
    };
  }

  Habit _habit(Map<String, dynamic> payload) {
    final id = payload['habitId'] ?? payload['id'];
    return state.habits.firstWhere(
      (habit) => habit.id == id,
      orElse: () => throw StateError('习惯已经删除'),
    );
  }

  HabitEvent _event(Map<String, dynamic> payload) {
    final id = payload['eventId'] ?? payload['id'];
    return state.events.firstWhere(
      (event) => event.id == id,
      orElse: () => throw StateError('这条记录已经删除'),
    );
  }

  static DateTime _localDate(Object? value) {
    if (value is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      final day = DateTime.tryParse(value);
      if (day != null && dateKeyLocal(day) == value) return day;
    }
    throw const FormatException('日期无效');
  }

  Future<int> _saveHabit(Map<String, dynamic> payload) async {
    final row = payload['habit'] as Map<String, dynamic>;
    final current = row['id'] == null ? null : _habit({'id': row['id']});
    final color = row['colorToken'] as String? ?? current?.colorToken ?? 'sky';
    if (!habitColorOptions.any((item) => item.token == color) &&
        !const {'blue', 'gold', 'coral', 'cyan'}.contains(color)) {
      throw const FormatException('标识色无效');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final habit = Habit(
      id: current?.id,
      name: row['name'] as String,
      type: HabitType.values.byName(row['type'] as String),
      period: PeriodType.values.byName(row['period'] as String),
      target: row['target'] as int,
      colorToken: color,
      iconId: row.containsKey('iconId')
          ? validIconId(row['iconId'])
          : current?.iconId,
      thresholdMode: ThresholdMode.values.byName(
        row['thresholdMode'] as String? ?? 'auto',
      ),
      fixedThreshold: row['fixedThreshold'] as int?,
      weekdays: (row['weekdays'] as List? ?? [1, 2, 3, 4, 5, 6, 7]).cast<int>(),
      createdAt: current?.createdAt ?? now,
      updatedAt: now,
    );
    final rawMinutes = (payload['reminders'] ?? payload['minutes']) as List?;
    final reminders = rawMinutes == null
        ? state.reminders.where((item) => item.habitId == current?.id).toList()
        : [
            for (final item in rawMinutes)
              Reminder(
                habitId: current?.id ?? 0,
                minuteOfDay: item is int ? item : item['minuteOfDay'] as int,
                enabled: item is int ? true : item['enabled'] as bool? ?? true,
              ),
          ];
    if (reminders.any((reminder) => reminder.enabled) &&
        state.notificationCapability == PermissionCapability.unavailable) {
      await state.requestNotificationPermission();
    }
    if (current == null) {
      return state.createHabit(habit: habit, newReminders: reminders);
    }
    await state.updateHabit(habit: habit, newReminders: reminders);
    return current.id!;
  }

  Future<Object?> execute(String action, Map<String, dynamic> payload) async {
    switch (action) {
      case 'ready':
        return snapshot();
      case 'planner':
        await state.updatePlanner(payload);
        return null;
      case 'saveHabit':
        return _saveHabit(payload);
      case 'record':
        final date = payload['date'] ?? payload['day'];
        final note = payload['note'] as String? ?? '';
        if ((date == null || date == dateKeyLocal(DateTime.now())) &&
            note.isEmpty) {
          return state.record(_habit(payload));
        }
        return state.recordForDate(
          _habit(payload),
          date == null ? DateTime.now() : _localDate(date),
          note: note,
        );
      case 'recordForDate':
        return state.recordForDate(
          _habit(payload),
          _localDate(payload['date'] ?? payload['day']),
          note: payload['note'] as String? ?? '',
        );
      case 'undo':
        return state.undo(_habit(payload));
      case 'editNote':
        await state.updateEventNote(_event(payload), payload['note'] as String);
      case 'deleteEvent':
        await state.deleteHistoryEvent(_event(payload));
      case 'archive':
        await state.setArchived(_habit(payload), payload['archived'] as bool);
      case 'deleteHabit':
        await state.deleteHabit(_habit(payload));
      case 'reorder':
        await state.reorderHabits((payload['ids'] as List).cast<int>());
      case 'setTheme':
        await state.setTheme(
          XingzhiThemePreference.values.byName(payload['themeMode'] as String),
        );
      case 'selectTab':
        await state.selectTab(AppTab.values.byName(payload['tab'] as String));
      case 'markQuoteShown':
        await state.markQuoteShown();
      case 'refreshNotifications':
        await state.refreshNotifications();
        return state.notificationCapability.name;
      case 'permission':
      case 'requestPermission':
        return (await state.requestNotificationPermission()).name;
      case 'openSettings':
        await openNotificationSettings();
      case 'exportJson':
      case 'exportCsv':
      case 'exportData':
        final format = switch (action) {
          'exportJson' => 'json',
          'exportCsv' => 'csv',
          _ => payload['format'],
        };
        if (format != 'json' && format != 'csv') {
          throw const FormatException('导出格式无效');
        }
        final csv = format == 'csv';
        final backup = state.backup;
        return _files.saveText(
          filename:
              'xingzhi-${csv ? 'records' : 'backup'}-${dateKeyLocal(DateTime.now())}.$format',
          content: csv
              ? await compute(_encodeCsv, backup)
              : await compute(encodeBackup, backup),
          mimeType: csv ? 'text/csv' : 'application/json',
        );
      case 'pickBackup':
        _selectedBackup = null;
        final content = await _files.pickText();
        if (content == null) return null;
        final selected = await compute(decodeBackup, content);
        _selectedBackup = selected;
        return backupData(selected);
      case 'restoreBackup':
      case 'importBackup':
        final selected = _selectedBackup;
        if (selected == null) throw StateError('请先选择备份文件');
        await state.restoreBackup(
          selected,
          restorePreferences: payload['restorePreferences'] as bool? ?? false,
        );
        _selectedBackup = null;
      default:
        throw UnsupportedError('不支持的操作：$action');
    }
    return null;
  }

  static String _encodeCsv(HabitBackup backup) =>
      exportEventsCsv(backup.habits, backup.events);
}

class GlisseApp extends StatefulWidget {
  const GlisseApp({super.key, required this.state});
  final AppState state;

  @override
  State<GlisseApp> createState() => _GlisseAppState();
}

class _GlisseAppState extends State<GlisseApp> with WidgetsBindingObserver {
  late final GlisseBridge _bridge = GlisseBridge(widget.state);
  WebViewController? _controller;
  String? _error;
  bool _ready = false;
  Future<void> _queue = Future<void>.value();
  Timer? _handshakeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    _handshakeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _ready) {
      final controller = _controller!;
      _enqueue(() async {
        if (!_current(controller)) return;
        await widget.state.refreshNotifications();
        await _update(controller, await _bridge.snapshot());
      });
    }
  }

  void _enqueue(Future<void> Function() operation) {
    _queue = _queue.then((_) => operation()).catchError((Object error) {
      _fail(error);
    });
  }

  bool _current(WebViewController controller) =>
      mounted && identical(controller, _controller);

  void _fail(Object error) {
    if (!mounted) return;
    _handshakeTimer?.cancel();
    setState(() {
      _error = _message(error);
      _ready = false;
    });
  }

  static String _message(Object error) => switch (error) {
    FormatException() => error.message,
    PlatformException() => error.message ?? error.code,
    ArgumentError() => error.message.toString(),
    StateError() => error.message,
    _ => error.toString(),
  };

  Future<void> _load() async {
    _handshakeTimer?.cancel();
    setState(() {
      _ready = false;
      _error = null;
      _controller = null;
    });
    try {
      await widget.state.initialize();
      if (!mounted) return;
      if (widget.state.errorMessage != null) {
        throw StateError(widget.state.errorMessage!);
      }
      final controller = WebViewController();
      final dark = switch (widget.state.preferences.themeMode) {
        XingzhiThemePreference.dark => true,
        XingzhiThemePreference.light => false,
        XingzhiThemePreference.system =>
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark,
      };
      await controller.setBackgroundColor(
        dark ? _darkBackground : _lightBackground,
      );
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.addJavaScriptChannel(
        'XingzhiNative',
        onMessageReceived: (message) {
          _enqueue(() => _receive(controller, message.message));
        },
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            final bundled =
                uri?.scheme == 'file' &&
                uri!.path.endsWith('/flutter_assets/$_asset');
            return bundled
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            if (_current(controller) && error.isForMainFrame == true) {
              _fail('本地界面载入失败：${error.description}');
            }
          },
        ),
      );
      if (!mounted) return;
      setState(() => _controller = controller);
      _handshakeTimer = Timer(const Duration(seconds: 25), () {
        if (_current(controller) && !_ready) _fail('本地界面未响应，请重新载入。');
      });
      await controller.loadFlutterAsset(_asset);
    } catch (error) {
      _fail(error);
    }
  }

  Future<void> _update(
    WebViewController controller,
    Map<String, dynamic> snapshot,
  ) async {
    if (!_current(controller)) return;
    await controller.runJavaScript(
      'window.xingzhiUpdate(${jsonEncode(snapshot)})',
    );
  }

  Future<void> _receive(WebViewController controller, String message) async {
    if (!_current(controller)) return;
    final Object? request;
    try {
      request = jsonDecode(message);
    } on FormatException {
      return;
    }
    if (request is! Map<String, dynamic>) return;
    final id = request['id'];
    if (id is! int && id is! String) return;
    final action = request['action'];
    try {
      if (action is! String) throw const FormatException('操作名称无效');
      final payload = request['payload'] ?? <String, dynamic>{};
      if (payload is! Map<String, dynamic>) {
        throw const FormatException('操作参数无效');
      }
      if (!_ready && action != 'ready') throw StateError('界面尚未就绪');
      final result = await _bridge.execute(action, payload);
      if (!_current(controller)) return;
      if (action == 'ready') {
        _handshakeTimer?.cancel();
        // The ready reply already carries the full snapshot.
      } else if (const {
        'selectTab',
        'setTheme',
        'markQuoteShown',
      }.contains(action)) {
        await _update(controller, {
          'preferences': preferenceData(widget.state.preferences),
        });
      } else if (!const {
        'exportData',
        'exportCsv',
        'exportJson',
        'pickBackup',
        'openSettings',
      }.contains(action)) {
        await _update(controller, await _bridge.snapshot());
      }
      if (!_current(controller)) return;
      await controller.runJavaScript(
        '((value) => window.xingzhiReply(${jsonEncode(id)}, '
        '{ok:true,data:value,value:value}))(${jsonEncode(result)})',
      );
      if (mounted) {
        setState(() {
          _ready = true;
          _error = null;
        });
      }
    } catch (error) {
      if (!_current(controller)) return;
      if (action == 'ready') _fail(error);
      await controller.runJavaScript(
        'window.xingzhiReply?.(${jsonEncode(id)}, '
        '${jsonEncode({'ok': false, 'error': _message(error)})})',
      );
    }
  }

  Future<void> _back() async {
    final controller = _controller;
    if (_ready && controller != null) {
      final handled = await controller.runJavaScriptReturningResult(
        'Boolean(window.xingzhiBack?.())',
      );
      if (handled == true || handled == 'true' || handled == 1) return;
    }
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = switch (widget.state.preferences.themeMode) {
      XingzhiThemePreference.dark => ThemeMode.dark,
      XingzhiThemePreference.light => ThemeMode.light,
      XingzhiThemePreference.system => ThemeMode.system,
    };
    return MaterialApp(
      title: '行止',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: const ColorScheme.light(primary: Colors.black),
      ),
      darkTheme: ThemeData(
        colorScheme: const ColorScheme.dark(primary: Colors.white),
      ),
      themeMode: themeMode,
      home: Builder(
        builder: (context) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          final background = dark ? _darkBackground : _lightBackground;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value:
                (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                    .copyWith(
                      statusBarColor: Colors.transparent,
                      systemNavigationBarColor: background,
                    ),
            child: PopScope(
              canPop: defaultTargetPlatform != TargetPlatform.android,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop &&
                    defaultTargetPlatform == TargetPlatform.android) {
                  unawaited(_back());
                }
              },
              child: Scaffold(
                backgroundColor: background,
                body: SafeArea(
                  // WKWebView exposes the bottom inset to the floating dock.
                  bottom: defaultTargetPlatform != TargetPlatform.iOS,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_controller != null)
                        WebViewWidget(controller: _controller!),
                      if (!_ready || _error != null)
                        ColoredBox(
                          color: background,
                          child: Center(
                            child: _error == null
                                ? const _LaunchView()
                                : Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _error!,
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 16),
                                        FilledButton(
                                          onPressed: _load,
                                          child: const Text('重试'),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LaunchView extends StatelessWidget {
  const _LaunchView();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? const Color(0xfff5f5f5) : const Color(0xff171717);
    final size = MediaQuery.sizeOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!MediaQuery.highContrastOf(context))
          Align(
            alignment: Alignment.bottomCenter,
            child: Image.asset(
              'assets/logo/yunshan.webp',
              width: double.infinity,
              height: size.width * 1.25,
              fit: BoxFit.fill,
              opacity: AlwaysStoppedAnimation(dark ? .26 : .8),
              excludeFromSemantics: true,
            ),
          ),
        Center(
          child: Semantics(
            label: '正在加载行止',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset(
                    'assets/logo/xingzhi.svg',
                    theme: SvgTheme(currentColor: ink),
                    width: 112,
                    height: 112,
                  ),
                  Text(
                    '行止',
                    style: TextStyle(
                      fontFamily: 'XingzhiDisplay',
                      fontWeight: FontWeight.bold,
                      fontSize: 32,
                      letterSpacing: 3,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
