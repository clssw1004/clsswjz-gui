import 'package:flutter/material.dart';

import '../../manager/app_config_manager.dart';
import '../../manager/l10n_manager.dart';
import '../../models/vo/activity_definition_vo.dart';
import '../../providers/activity_checkin_provider.dart';
import '../common/selection_sheet_shell.dart';
import 'activity_checkin_sheet.dart';

/// 记账页「打卡活动」组件。
///
/// 展示最多 [maxDisplayCount] 个活动的**本月**打卡次数：
/// - 点击某一行 → 直接对该活动打卡（弹窗内确认，避免误触）
/// - 点击标题行 → 打开活动选择器，选完再打卡
///
/// 展示哪些活动由 UI 设置中的 `activityStatsDefIds` 决定；
/// 未配置时自动取本月打卡次数最多的前几个。
class ActivityStatsCard extends StatelessWidget {
  /// 最多展示的活动数量
  static const int maxDisplayCount = 3;

  final ActivityCheckinProvider provider;

  /// 查看全部（跳转活动打卡页）
  final VoidCallback? onViewAll;

  const ActivityStatsCard({
    super.key,
    required this.provider,
    this.onViewAll,
  });

  /// 计算需要展示的活动列表
  List<ActivityDefinitionVO> _displayDefinitions() {
    final defs = provider.definitions;
    if (defs.isEmpty) return const [];

    final configuredIds = AppConfigManager.instance.uiConfig.activityStatsDefIds;
    if (configuredIds.isNotEmpty) {
      final byId = {for (final d in defs) d.id: d};
      return configuredIds
          .map((id) => byId[id])
          .whereType<ActivityDefinitionVO>()
          .take(maxDisplayCount)
          .toList();
    }

    // 未配置：取本月打卡次数最多的前几个
    final sorted = List<ActivityDefinitionVO>.from(defs)
      ..sort((a, b) =>
          provider.monthCountOf(b.id).compareTo(provider.monthCountOf(a.id)));
    return sorted.take(maxDisplayCount).toList();
  }

  /// 打卡：弹窗确认后写库并反馈
  Future<void> _checkIn(BuildContext context, ActivityDefinitionVO def) async {
    final result = await ActivityCheckinSheet.show(
      context,
      definition: def,
      provider: provider,
    );
    if (result == null || !context.mounted) return;

    final ok = await provider.checkIn(def.id, remark: result.remark);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? '${def.emoji} ${L10nManager.l10n.checkInSuccess}'
            : L10nManager.l10n.activityLimitReachedHint),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// 打开活动选择器，选完再打卡
  Future<void> _pickAndCheckIn(BuildContext context) async {
    final picked = await showModalBottomSheet<ActivityDefinitionVO>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      elevation: 0,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ActivityPickerSheet(provider: provider),
    );
    if (picked == null || !context.mounted) return;
    await _checkIn(context, picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = L10nManager.l10n;

    final defs = _displayDefinitions();
    if (defs.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withAlpha(80),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant, width: 0.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题行 —— 点击打开活动选择器
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _pickAndCheckIn(context),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                child: Row(
                  children: [
                    Icon(Icons.emoji_events_outlined,
                        size: 18, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      l10n.activityStatsCardTitle,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    Text(
                      l10n.thisMonth,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Divider(height: 1, color: colorScheme.outlineVariant.withAlpha(80)),
          // 活动行 —— 点击直接对该活动打卡
          ...defs.map((def) => _buildRow(context, def)),
          // 查看全部
          if (onViewAll != null) ...[
            Divider(height: 1, color: colorScheme.outlineVariant.withAlpha(80)),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onViewAll,
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.all,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded,
                            size: 16, color: colorScheme.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, ActivityDefinitionVO def) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bgColor = Color(def.color);
    final monthCount = provider.monthCountOf(def.id);
    final limit = def.maxDailyCount;
    final limitReached =
        limit != null && provider.myTodayCountOf(def.id) >= limit;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _checkIn(context, def),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: bgColor.withAlpha(30),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(def.emoji, style: theme.textTheme.bodyMedium),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  def.name,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (limitReached)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(Icons.block,
                      size: 14, color: colorScheme.onSurfaceVariant),
                ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: bgColor.withAlpha(28),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  L10nManager.l10n.activityTimes(monthCount),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: bgColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 活动选择面板 —— 从全部活动中选一个用于打卡
class _ActivityPickerSheet extends StatelessWidget {
  final ActivityCheckinProvider provider;

  const _ActivityPickerSheet({required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = L10nManager.l10n;
    final defs = provider.definitions;

    return SelectionSheetShell(
      headerIcon: Icons.emoji_events_outlined,
      headerTitle: l10n.selectActivity,
      children: [
        Divider(height: 1, color: colorScheme.outlineVariant.withAlpha(40)),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: defs.length,
            itemBuilder: (ctx, index) {
              final def = defs[index];
              final bgColor = Color(def.color);
              final limit = def.maxDailyCount;
              final limitReached =
                  limit != null && provider.myTodayCountOf(def.id) >= limit;

              return ListTile(
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: bgColor.withAlpha(30),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(def.emoji,
                      style: theme.textTheme.titleMedium),
                ),
                title: Text(def.name),
                subtitle: Text(
                  '${l10n.thisMonth} ${l10n.activityTimes(provider.monthCountOf(def.id))}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                trailing: limitReached
                    ? Icon(Icons.block,
                        size: 18, color: colorScheme.onSurfaceVariant)
                    : Icon(Icons.chevron_right_rounded,
                        size: 20, color: colorScheme.onSurfaceVariant),
                onTap: () => Navigator.pop(ctx, def),
              );
            },
          ),
        ),
      ],
    );
  }
}
