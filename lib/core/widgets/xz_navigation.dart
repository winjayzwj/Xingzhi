import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../domain/models.dart';
import '../theme/xingzhi_tokens.dart';
import 'xz_pressable.dart';

class XzScaffold extends StatelessWidget {
  const XzScaffold({
    super.key,
    required this.selectedTab,
    required this.onTabSelected,
    required this.body,
    this.floatingActionButton,
  });

  final AppTab selectedTab;
  final ValueChanged<AppTab> onTabSelected;
  final Widget body;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Scaffold(
      backgroundColor: tokens.background,
      body: SafeArea(child: body),
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: tokens.shadow,
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                _NavItem(
                  tab: AppTab.home,
                  label: '目标',
                  selected: selectedTab,
                  onTap: onTabSelected,
                ),
                _NavItem(
                  tab: AppTab.selfDiscipline,
                  label: '律己',
                  selected: selectedTab,
                  onTap: onTabSelected,
                ),
                _NavItem(
                  tab: AppTab.stats,
                  label: '统计',
                  selected: selectedTab,
                  onTap: onTabSelected,
                ),
                _NavItem(
                  tab: AppTab.profile,
                  label: '我的',
                  selected: selectedTab,
                  onTap: onTabSelected,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final String label;
  final AppTab selected;
  final ValueChanged<AppTab> onTap;

  String get _asset {
    final name = switch (tab) {
      AppTab.home => 'target',
      AppTab.selfDiscipline => 'self_discipline',
      AppTab.stats => 'stats',
      AppTab.profile => 'profile',
    };
    return 'assets/icons/$name-${selected == tab ? 'on' : 'off'}.svg';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    final isSelected = selected == tab;
    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        child: XzPressable(
          onTap: () => onTap(tab),
          borderRadius: BorderRadius.circular(28),
          scale: .94,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: isSelected ? 1 : .9,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: SvgPicture.asset(_asset, width: 23, height: 23),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                style: Theme.of(context).textTheme.labelSmall!.copyWith(
                  color: isSelected ? tokens.brand : tokens.secondaryText,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class XzFab extends StatelessWidget {
  const XzFab({
    super.key,
    required this.onPressed,
    this.icon = Icons.add_rounded,
    this.tooltip = '新建习惯',
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = XingzhiTokens.of(context);
    return Semantics(
      button: true,
      label: tooltip,
      child: XzPressable(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        scale: .92,
        child: Material(
          color: tokens.brand,
          borderRadius: BorderRadius.circular(18),
          elevation: 7,
          shadowColor: tokens.shadow,
          child: SizedBox(
            width: 58,
            height: 58,
            child: Tooltip(
              message: tooltip,
              child: Icon(icon, color: Colors.white, size: 28),
            ),
          ),
        ),
      ),
    );
  }
}
