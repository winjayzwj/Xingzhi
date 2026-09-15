import 'package:flutter/material.dart';

import '../core/theme/xingzhi_tokens.dart';
import '../domain/models.dart';
import '../features/home/home_page.dart';
import '../features/profile/profile_page.dart';
import '../features/quote/quote_page.dart';
import '../features/self_discipline/self_discipline_page.dart';
import '../features/stats/stats_page.dart';
import 'app_state.dart';

class XingzhiApp extends StatefulWidget {
  const XingzhiApp({super.key, required this.state});

  final AppState state;

  @override
  State<XingzhiApp> createState() => _XingzhiAppState();
}

class _XingzhiAppState extends State<XingzhiApp> {
  @override
  void initState() {
    super.initState();
    widget.state.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        final themeMode = switch (widget.state.preferences.themeMode) {
          XingzhiThemePreference.system => ThemeMode.system,
          XingzhiThemePreference.light => ThemeMode.light,
          XingzhiThemePreference.dark => ThemeMode.dark,
        };
        return MaterialApp(
          title: '行止',
          debugShowCheckedModeBanner: false,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: themeMode,
          home: _RootView(state: widget.state),
        );
      },
    );
  }
}

class _RootView extends StatelessWidget {
  const _RootView({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    if (state.isLoading) return const _LoadingView();
    if (state.errorMessage != null) {
      return _ErrorView(
        message: state.errorMessage!,
        onRetry: state.initialize,
      );
    }
    if (state.shouldShowQuote) return QuotePage(state: state);
    return switch (state.preferences.selectedTab) {
      AppTab.home => HomePage(state: state),
      AppTab.selfDiscipline => SelfDisciplinePage(state: state),
      AppTab.stats => StatsPage(state: state),
      AppTab.profile => ProfilePage(state: state),
    };
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Scaffold(
      body: Center(child: CircularProgressIndicator(color: tokens.brand)),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 42),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton(onPressed: onRetry, child: const Text('重试')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
