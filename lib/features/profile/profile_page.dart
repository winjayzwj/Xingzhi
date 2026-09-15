import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../core/theme/xingzhi_tokens.dart';
import '../../core/widgets/xz_navigation.dart';
import '../../core/widgets/xz_pressable.dart';
import '../../core/widgets/xz_toast.dart';
import '../../domain/models.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return XzScaffold(
      selectedTab: AppTab.profile,
      onTabSelected: state.selectTab,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 104),
        children: [
          Text('我的', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 24),
          _ProfileRow(
            icon: Icons.palette_outlined,
            title: '外观',
            subtitle: _themeLabel(state.preferences.themeMode),
            onTap: () => _showThemePicker(context),
          ),
          _ProfileRow(
            icon: Icons.storage_outlined,
            title: '数据状态',
            subtitle: '${state.habits.length} 个习惯 · ${state.events.length} 条记录',
            onTap: () => showXzToast(context, '数据保存在本机 SQLite 中'),
          ),
          const SizedBox(height: 28),
          Text('关于', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            decoration: BoxDecoration(
              color: tokens.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: tokens.secondaryText,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '行止',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                    Text(
                      'v1.0.0',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: tokens.secondaryText),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Divider(color: tokens.divider, height: 1),
                ),
                Row(
                  children: [
                    Icon(Icons.code_rounded, color: tokens.secondaryText),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '开发者',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                    Text(
                      '曾文杰',
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: tokens.secondaryText),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showThemePicker(BuildContext context) async {
    final selected = await showModalBottomSheet<XingzhiThemePreference>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: XingzhiTokens.of(context).divider,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(height: 16),
              Text('外观主题', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final option in XingzhiThemePreference.values)
                ListTile(
                  title: Text(_themeLabel(option)),
                  trailing: state.preferences.themeMode == option
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(context, option),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected != null) await state.setTheme(selected);
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return XzPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      scale: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 2),
        child: Row(
          children: [
            Icon(icon, color: tokens.secondaryText, size: 23),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: tokens.secondaryText),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: tokens.secondaryText),
          ],
        ),
      ),
    );
  }
}

String _themeLabel(XingzhiThemePreference value) => switch (value) {
  XingzhiThemePreference.system => '跟随系统',
  XingzhiThemePreference.light => '浅色',
  XingzhiThemePreference.dark => '深色',
};
