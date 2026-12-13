import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_state.dart';
import '../core/app_identity.dart';
import '../core/data/data_file_service.dart';
import '../core/notifications/notification_service.dart';
import '../domain/backup_rules.dart';
import '../domain/cycle.dart';
import '../domain/models.dart';
import 'common.dart';
import 'habits.dart';
import 'updates.dart';

String _csv(HabitBackup data) => exportEventsCsv(data.habits, data.events);

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.state, this.updates});
  final AppState state;
  final AndroidUpdates? updates;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> with WidgetsBindingObserver {
  final files = DataFileService();
  AppState get state => widget.state;
  bool busy = false;
  bool checking = false;
  int? downloadPercent;
  late final updates = widget.updates ?? AndroidUpdates();
  late Future<InstalledVersion> version = updates.installed();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshBadge());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !checking) {
      unawaited(
        updates.awaitingPermission ? _resumeInstall() : _refreshBadge(),
      );
    }
  }

  Future<void> _resumeInstall() async {
    setState(() {
      checking = true;
      downloadPercent = 100;
    });
    try {
      final result = await updates.resumeInstall();
      if (mounted && result == 'permission') {
        notice(context, '未获得安装权限，可点「检查更新」重试');
      }
    } catch (_) {
      if (mounted) notice(context, '无法继续安装，请重新检查更新');
    } finally {
      if (mounted) _finishCheck();
    }
  }

  void _finishCheck() => setState(() {
    checking = false;
    downloadPercent = null;
  });

  String get _updateTitle => switch (downloadPercent) {
    100 => '正在验证安装包…',
    final int percent => '正在下载更新  $percent%',
    null => checking ? '正在检查更新…' : '检查更新',
  };

  Future<void> _refreshBadge() async {
    final before = updates.available;
    try {
      final local = await version;
      if (!mounted) return;
      await updates.check(local.code);
    } catch (_) {
      // The profile remains usable offline. Only explicit checks report errors.
    } finally {
      if (mounted && before != updates.available) setState(() {});
    }
  }

  Future<void> checkUpdate(InstalledVersion? installed) async {
    if (checking) return;
    setState(() => checking = true);
    var opening = false;
    try {
      installed ??= await (version = updates.installed());
      if (!mounted) return;
      final update = await updates.check(installed.code, manual: true);
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      if (update == null) {
        notice(context, '暂无可用更新');
        return;
      }
      final size = (update.size / (1024 * 1024)).toStringAsFixed(1);
      final source = update.source == UpdateSource.github ? 'GitHub · ' : '';
      final accepted = await confirm(
        context,
        '发现新版本 ${update.version}',
        '${update.notes}\n\n$source$size MB\n下载完成后将自动打开系统安装界面。',
        action: '立即更新',
      );
      if (!accepted || !mounted) return;
      opening = true;
      setState(() => downloadPercent = 0);
      await updates.openDownload(
        update,
        onProgress: (value) {
          final percent = (value * 100).round();
          if (mounted && downloadPercent != percent) {
            setState(() => downloadPercent = percent);
          }
        },
      );
    } catch (error) {
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      notice(context, switch (error) {
        GitHubReleaseMissing() when opening => '此版本已下架，请重新检查更新',
        GitHubReleaseMissing() => 'GitHub 暂无可用版本，备用服务暂时无法连接',
        TimeoutException() || SocketException() => '无法连接更新服务，请检查网络后重试',
        PlatformException(:final message) when opening =>
          message ?? '无法开始安装，请重试',
        FormatException() when opening => '安装包已变更或校验失败，请重新检查更新',
        _ => opening ? '暂时无法下载，请重新检查更新' : '检查更新失败，请稍后重试',
      });
    } finally {
      if (mounted) _finishCheck();
    }
  }

  Future<void> about(InstalledVersion? local) => showDialog<void>(
    context: context,
    builder: (dialog) {
      final text = Theme.of(dialog).textTheme;
      return AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        scrollable: true,
        title: const Column(
          spacing: 12,
          children: [HabitLogo(size: 68), Text(androidAppName)],
        ),
        contentPadding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
        content: Column(
          children: [
            Text(
              local == null ? '暂时无法读取版本' : '版本 ${local.name} (${local.code})',
              style: text.bodySmall,
            ),
            const SizedBox(height: 20),
            const Text('记录每日习惯、专注时间和倒数日。数据保存在本机，换机前请导出 JSON 备份。'),
            const Divider(height: 32),
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('开发者', style: text.bodySmall),
                Text('曾文杰', style: text.bodyLarge),
              ],
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actions: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('知道了'),
            ),
          ),
        ],
      );
    },
  );

  Future<void> changeAppearance(Future<void> update) async {
    try {
      await update;
    } catch (_) {
      if (mounted) notice(context, '外观设置未能保存，请重试');
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      notice(context, switch (e) {
        FormatException(:final message) => message,
        PlatformException(:final message) => message ?? '系统暂时无法执行此操作',
        _ => '操作未完成，请稍后重试',
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> export({required bool csv}) async {
    final date = dateKeyLocal(DateTime.now());
    final content = await compute(csv ? _csv : encodeBackup, state.backup);
    if (!mounted) return;
    final saved = await files.saveText(
      filename: csv
          ? '$androidAppName-记录-$date.csv'
          : '$androidAppName-备份-$date.json',
      content: content,
      mimeType: csv ? 'text/csv' : 'application/json',
    );
    if (saved != null && mounted) {
      notice(context, csv ? '已导出打卡记录' : '已保存 JSON 备份');
    }
  }

  Future<void> restore() async {
    final text = await files.pickText();
    if (text == null || !mounted) return;
    final HabitBackup data;
    try {
      data = await compute(decodeBackup, text);
    } on FormatException catch (e) {
      throw FormatException('请选择「$androidAppName」导出的 JSON 备份。\n${e.message}');
    }
    if (!mounted) return;
    final date = dateKeyLocal(
      DateTime.fromMillisecondsSinceEpoch(data.exportedAt),
    );
    final dates = data.planner['dates']?.length ?? 0;
    final sessions = data.planner['sessions']?.length ?? 0;
    var preferences = false;
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('恢复备份？'),
        scrollable: true,
        insetPadding: const EdgeInsets.all(16),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text(
              '$date 导出\n${data.habits.length} 个习惯、${data.events.length} 条记录、${data.reminders.length} 个提醒、$dates 个倒数日和 $sessions 轮计时。',
            ),
            const Text('将追加到本机，保留已有记录。重复恢复会产生副本。'),
            StatefulBuilder(
              builder: (_, update) => CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('同时恢复外观和默认页面'),
                value: preferences,
                onChanged: (on) => update(() => preferences = on ?? false),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('确认追加'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await state.restoreBackup(data, restorePreferences: preferences);
    if (mounted) {
      notice(
        context,
        '已恢复 ${data.habits.length} 个习惯和 ${data.events.length} 条记录',
      );
    }
  }

  Widget row(
    IconData icon,
    String title,
    VoidCallback? tap, {
    String? subtitle,
    double? rowHeight,
    AndroidRelease? available,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    minTileHeight:
        rowHeight ?? (subtitle == null ? kMinInteractiveDimension : null),
    minVerticalPadding: rowHeight != null ? 2 : null,
    leading: Icon(icon, size: rowHeight != null ? 20 : null),
    title: subtitle == null
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              title,
              style: Theme.of(context).textTheme.bodyMedium,
              maxLines: 1,
              softWrap: false,
            ),
          )
        : Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: available == null
        ? const Icon(Icons.chevron_right_rounded)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: '有新版本 ${available.version}',
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/android/update_available.png',
                    key: const ValueKey('update-available'),
                    width: 24,
                    height: 24,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.arrow_circle_up_rounded,
                      color: Color(0xff0da85a),
                      size: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
    onTap: busy ? null : tap,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final text = Theme.of(context).textTheme;
      final active = state.activeHabits.length;
      final capability = state.notificationCapability;
      final backupHeight = MediaQuery.textScalerOf(context).scale(14) > 16
          ? kMinInteractiveDimension
          : MediaQuery.accessibleNavigationOf(context)
          ? 44.0
          : 40.0;
      const panelPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
      const themes = {
        XingzhiThemePreference.system: '跟随系统',
        XingzhiThemePreference.light: '浅色',
        XingzhiThemePreference.dark: '深色',
      };
      return ListView(
        key: const PageStorageKey('android-profile'),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 108),
        children: [
          Row(
            children: [
              Expanded(child: Text('我的', style: text.headlineMedium)),
              const HabitLogo(size: 42),
            ],
          ),
          const SizedBox(height: 12),
          Panel(
            padding: panelPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                row(
                  Icons.checklist_rounded,
                  '习惯管理',
                  () => manageHabits(context, state),
                  subtitle:
                      '进行中 $active 项 · 已归档 ${state.habits.length - active} 项',
                ),
                const Divider(),
                Text('外观', style: text.titleMedium),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final t in themes.entries)
                      ChoiceChip(
                        label: Text(t.value),
                        selected: t.key == state.preferences.themeMode,
                        onSelected: busy
                            ? null
                            : (on) {
                                if (on) changeAppearance(state.setTheme(t.key));
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('主题色', style: text.titleMedium),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final palette in PandaPalette.values)
                      Expanded(
                        child: _PaletteOption(
                          palette: palette,
                          selected: palette == state.preferences.palette,
                          onTap: busy
                              ? null
                              : () =>
                                    changeAppearance(state.setPalette(palette)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: panelPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('通知与提醒', style: text.titleMedium),
                const SizedBox(height: 6),
                Text(switch (capability) {
                  PermissionCapability.available => '已开启通知，提醒时间可在习惯里设置。',
                  PermissionCapability.degraded =>
                    '通知已开启，提醒可能延迟。可检查精确闹钟权限和系统时区。',
                  PermissionCapability.unavailable =>
                    '通知暂不可用，请在系统中允许「$androidAppName」发送通知。',
                }, style: text.bodyMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    if (capability != PermissionCapability.available)
                      FilledButton.tonal(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                await state.requestNotificationPermission();
                              }),
                        child: Text(
                          capability == PermissionCapability.degraded
                              ? '检查权限'
                              : '开启通知',
                        ),
                      ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => run(openNotificationSettings),
                      child: const Text('系统设置'),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => run(state.refreshNotifications),
                      child: const Text('刷新状态'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('数据与备份', style: text.titleMedium),
                const SizedBox(height: 2),
                if (busy) const LinearProgressIndicator(),
                row(
                  Icons.file_download_outlined,
                  '导出 JSON 备份',
                  () => run(() => export(csv: false)),
                  rowHeight: backupHeight,
                ),
                row(
                  Icons.table_chart_outlined,
                  '导出 CSV 表格',
                  () => run(() => export(csv: true)),
                  rowHeight: backupHeight,
                ),
                row(
                  Icons.restore_rounded,
                  '恢复备份',
                  () => run(restore),
                  rowHeight: backupHeight,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: FutureBuilder(
              future: version,
              builder: (_, snapshot) {
                final local = snapshot.data;
                final loading =
                    snapshot.connectionState != ConnectionState.done;
                return Column(
                  children: [
                    row(
                      Icons.system_update_rounded,
                      _updateTitle,
                      checking || loading ? null : () => checkUpdate(local),
                      available: updates.available,
                    ),
                    const Divider(height: 1, indent: 44),
                    row(
                      Icons.info_outline_rounded,
                      '关于$androidAppName',
                      () => about(local),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      );
    },
  );
}

class _PaletteOption extends StatelessWidget {
  const _PaletteOption({
    required this.palette,
    required this.selected,
    required this.onTap,
  });
  final PandaPalette palette;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final (:label, :background, :accent) = palette.tones(dark);
    final outline = theme.colorScheme.outlineVariant;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        key: ValueKey('palette-${palette.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            spacing: 6,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: background,
                  border: Border.all(
                    width: selected ? 2 : 1,
                    color: selected ? accent : outline.withValues(alpha: .65),
                  ),
                ),
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: accent,
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          color: dark ? background : Colors.white,
                          size: 20,
                        )
                      : null,
                ),
              ),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: selected ? accent : theme.colorScheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
