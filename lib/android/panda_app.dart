import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../app/app_state.dart';
import '../core/app_identity.dart';
import '../domain/cycle.dart';
import '../domain/models.dart';
import 'common.dart';
import 'planner.dart';
import 'profile.dart';
import 'quick_add.dart';
import 'stats.dart';
import 'today.dart';
import 'updates.dart';

class PandaApp extends StatefulWidget {
  const PandaApp({super.key, required this.state});
  final AppState state;
  @override
  State<PandaApp> createState() => _PandaAppState();
}

class _PandaAppState extends State<PandaApp> with WidgetsBindingObserver {
  AppState get data => widget.state;
  final updates = AndroidUpdates();
  Timer? alarm;
  final themes = <(PandaPalette, Brightness), ThemeData>{};
  ThemeData theme(Brightness brightness) {
    final palette = data.preferences.palette;
    return themes.putIfAbsent((
      palette,
      brightness,
    ), () => bambooTheme(brightness, palette));
  }

  final messenger = GlobalKey<ScaffoldMessengerState>();
  bool refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    data.addListener(_schedule);
    data.initialize();
  }

  @override
  void dispose() {
    data.removeListener(_schedule);
    WidgetsBinding.instance.removeObserver(this);
    alarm?.cancel();
    super.dispose();
  }

  // Wake only for the next deadline or date change. The dial owns its ticks.
  void _schedule() {
    alarm?.cancel();
    if (data.isLoading || data.errorMessage != null || refreshing) return;
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final end = data.planner['timer']?['endsAt'] as int?;
    final wake = end != null && end < midnight.millisecondsSinceEpoch
        ? DateTime.fromMillisecondsSinceEpoch(end)
        : midnight;
    alarm = Timer(
      wake.difference(now) + const Duration(milliseconds: 50),
      _refresh,
    );
  }

  Future<void> _refresh() async {
    if (refreshing || data.isLoading || data.errorMessage != null) return;
    refreshing = true;
    alarm?.cancel();
    try {
      await data.refreshNotifications();
    } catch (_) {
      if (mounted) {
        messenger.currentState?.showSnackBar(
          const SnackBar(content: Text('暂时无法刷新记录，稍后再试')),
        );
        alarm = Timer(const Duration(minutes: 1), _refresh);
      }
      return;
    } finally {
      refreshing = false;
    }
    if (mounted) _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: data,
    builder: (context, _) => MaterialApp(
      title: androidAppName,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messenger,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeAnimationDuration:
          MediaQuery.maybeDisableAnimationsOf(context) == true
          ? Duration.zero
          : const Duration(milliseconds: 200),
      themeAnimationCurve: Curves.easeOutCubic,
      themeMode: switch (data.preferences.themeMode) {
        XingzhiThemePreference.system => ThemeMode.system,
        XingzhiThemePreference.dark => ThemeMode.dark,
        XingzhiThemePreference.light => ThemeMode.light,
      },
      home: data.isLoading || data.errorMessage != null
          ? Scaffold(
              body: CloudBackdrop(
                child: SafeArea(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const HabitLogo(size: 104),
                        const SizedBox(height: 14),
                        const Text(
                          androidAppName,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (data.errorMessage != null) ...[
                          const SizedBox(height: 12),
                          const Text('未能打开本地记录'),
                          FilledButton(
                            onPressed: data.initialize,
                            child: const Text('重试'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            )
          : _Shell(data, updates),
    ),
  );
}

const _tabs = [
  (AppTab.home, '今日', 'today'),
  (AppTab.focus, '专注', 'focus'),
  (AppTab.stats, '统计', 'stats'),
  (AppTab.profile, '我的', 'profile'),
];

class _Shell extends StatelessWidget {
  const _Shell(this.data, this.updates);
  final AndroidUpdates updates;
  final AppState data;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final current = data.preferences.selectedTab;
    final index = _tabs.indexWhere((tab) => tab.$1 == current).clamp(0, 3);
    final tab = _tabs[index].$1;
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Finish the fade above the system bar, then carry its color to the edge.
    const fadeHeight = 84.0;
    final fadeEnd = fadeHeight / (fadeHeight + bottom);
    final background = theme.scaffoldBackgroundColor;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarContrastEnforced: false,
            systemNavigationBarIconBrightness: dark
                ? Brightness.light
                : Brightness.dark,
          ),
      child: PopScope(
        canPop: tab == AppTab.home,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) switchTab(context, data, AppTab.home);
        },
        child: Scaffold(
          body: CloudBackdrop(
            child: Stack(
              fit: StackFit.expand,
              children: [
                SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: switch (tab) {
                        AppTab.focus => FocusPage(state: data),
                        AppTab.stats => StatsPage(state: data),
                        AppTab.profile => ProfilePage(
                          state: data,
                          updates: updates,
                        ),
                        _ => TodayPage(
                          state: data,
                          key: PageStorageKey(dateKeyLocal(DateTime.now())),
                        ),
                      },
                    ),
                  ),
                ),
                if (MediaQuery.viewInsetsOf(context).bottom == 0) ...[
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: fadeHeight + bottom,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0, fadeEnd / 2, fadeEnd],
                            colors: [
                              background.withValues(alpha: 0),
                              background.withValues(alpha: .61),
                              background,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: _Dock(data, index, bottom > 0 ? 4 : 8),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dock extends StatefulWidget {
  const _Dock(this.data, this.index, this.gap);
  final AppState data;
  final int index;
  final double gap;

  @override
  State<_Dock> createState() => _DockState();
}

class _DockState extends State<_Dock> {
  double? drag;
  static const _duration = Duration(milliseconds: 180);

  void select(int index) {
    switchTab(context, widget.data, _tabs[index].$1);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _layout);

  Widget _layout(BuildContext context, BoxConstraints box) {
    // Spend the side margins before shrinking any of the four tap targets.
    const minimum = 4 * kMinInteractiveDimension + 8 + 10 + 56;
    final margin = ((box.maxWidth - minimum) / 2).clamp(0.0, 16.0);
    final colors = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final solid = MediaQuery.highContrastOf(context);
    final dark = colors.brightness == Brightness.dark;
    final radius = BorderRadius.circular(32);
    final edge = BorderSide(
      color: solid
          ? colors.outline
          : dark
          ? Colors.white30
          : Colors.white,
    );
    return Container(
      constraints: const BoxConstraints(maxWidth: 448),
      padding: EdgeInsets.fromLTRB(margin, 0, margin, widget.gap),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: dark ? .04 : .14),
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                shape: StadiumBorder(side: edge),
                clipBehavior: Clip.antiAlias,
                color: solid
                    ? colors.surface
                    : Color.lerp(
                        colors.surface,
                        colors.secondaryContainer,
                        dark ? .12 : .45,
                      ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final width = box.maxWidth / _tabs.length;
                      void follow(Offset p) => setState(
                        () => drag = (p.dx / width - .5).clamp(
                          0.0,
                          _tabs.length - 1.0,
                        ),
                      );
                      return GestureDetector(
                        excludeFromSemantics: true,
                        onHorizontalDragStart: (e) => follow(e.localPosition),
                        onHorizontalDragUpdate: (e) => follow(e.localPosition),
                        onHorizontalDragCancel: () =>
                            setState(() => drag = null),
                        onHorizontalDragEnd: (_) {
                          final index = drag?.round() ?? widget.index;
                          setState(() => drag = null);
                          select(index);
                        },
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Positioned(
                              left: 0,
                              top: 1,
                              bottom: 1,
                              width: width,
                              child: AnimatedSlide(
                                offset: Offset(
                                  drag ?? widget.index.toDouble(),
                                  0,
                                ),
                                duration: reduced || drag != null
                                    ? Duration.zero
                                    : _duration,
                                curve: Curves.easeOutCubic,
                                child: DecoratedBox(
                                  key: const ValueKey('panda-tab-indicator'),
                                  decoration: ShapeDecoration(
                                    color: dark
                                        ? colors.secondaryContainer
                                        : Colors.white,
                                    shape: StadiumBorder(side: edge),
                                    shadows: [
                                      BoxShadow(
                                        color: colors.primary.withValues(
                                          alpha: dark ? .03 : .10,
                                        ),
                                        blurRadius: 9,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Align(
                                    alignment: const Alignment(0, .80),
                                    child: Container(
                                      width: 14,
                                      height: 3,
                                      decoration: ShapeDecoration(
                                        color: colors.primary,
                                        shape: const StadiumBorder(),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                for (final (i, item) in _tabs.indexed)
                                  Expanded(
                                    child: IconButton(
                                      onPressed: () => select(i),
                                      tooltip: item.$2,
                                      isSelected: i == widget.index,
                                      style: IconButton.styleFrom(
                                        minimumSize: const Size.square(48),
                                        padding: EdgeInsets.zero,
                                      ),
                                      icon: _TabArt(
                                        id: item.$3,
                                        selected: i == widget.index,
                                        duration: reduced
                                            ? Duration.zero
                                            : _duration,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          GlassPress(
            child: IconButton.filled(
              onPressed: () => showQuickAdd(context, widget.data),
              tooltip: '新建',
              style:
                  IconButton.styleFrom(
                    fixedSize: const Size.square(56),
                    side: edge,
                    elevation: 3,
                    shadowColor: colors.primary.withValues(alpha: .35),
                  ).copyWith(
                    backgroundBuilder: solid
                        ? null
                        : (_, _, child) => DecoratedBox(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment(-.35, -1),
                                end: Alignment(.3, 1),
                                colors: [
                                  Colors.white30,
                                  Colors.transparent,
                                  Colors.black12,
                                ],
                                stops: [0, .47, 1],
                              ),
                            ),
                            child: child,
                          ),
                  ),
              icon: CustomPaint(
                size: const Size.square(28),
                painter: _RaisedPlus(colors.onPrimary, solid),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabArt extends StatelessWidget {
  const _TabArt({
    required this.id,
    required this.selected,
    required this.duration,
  });
  final String id;
  final bool selected;
  final Duration duration;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(0, -2.5),
    // Scaling around the baseline lifts the selected icon without moving its hit area.
    child: AnimatedScale(
      alignment: Alignment.bottomCenter,
      scale: selected ? 1 : .82,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: Image.asset(
        'assets/android/nav/$id.png',
        width: 34,
        height: 34,
        excludeFromSemantics: true,
      ),
    ),
  );
}

class _RaisedPlus extends CustomPainter {
  const _RaisedPlus(this.ink, this.solid);
  final Color ink;
  final bool solid;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final arms = Path()
      ..moveTo(center.dx, 3.5)
      ..lineTo(center.dx, size.height - 3.5)
      ..moveTo(3.5, center.dy)
      ..lineTo(size.width - 3.5, center.dy);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 6.5
      ..color = ink;
    if (!solid) {
      canvas.drawPath(
        arms.shift(const Offset(0, 1.6)),
        paint..color = Color.lerp(ink, Colors.black, .30)!,
      );
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(ink, Colors.white, .18)!,
          ink,
          Color.lerp(ink, Colors.black, .10)!,
        ],
      ).createShader(Offset.zero & size);
    }
    canvas.drawPath(arms, paint);
  }

  @override
  bool shouldRepaint(_RaisedPlus old) => ink != old.ink || solid != old.solid;
}
