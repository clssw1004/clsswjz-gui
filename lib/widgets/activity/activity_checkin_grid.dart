import 'package:flutter/material.dart';

import '../../manager/l10n_manager.dart';
import '../../models/vo/activity_definition_vo.dart';
import '../../theme/theme_spacing.dart';

/// 活动打卡宫格。
///
/// 交互约定：
/// - **点击卡片** = 打开打卡面板（高频操作，最易触发的手势）
/// - **点击右上角图标** = 进入活动详情（低频操作，提供可见入口）
class ActivityCheckinGrid extends StatelessWidget {
  final List<ActivityDefinitionVO> definitions;
  final Map<String, int> totalCounts;
  final Map<String, int> myTodayCounts;

  /// 点击卡片 —— 打卡
  final void Function(ActivityDefinitionVO vo) onCheckIn;

  /// 点击右上角图标 —— 查看详情
  final void Function(ActivityDefinitionVO vo) onTapDetail;

  const ActivityCheckinGrid({
    super.key,
    required this.definitions,
    required this.totalCounts,
    required this.myTodayCounts,
    required this.onCheckIn,
    required this.onTapDetail,
  });

  @override
  Widget build(BuildContext context) {
    final spacing = Theme.of(context).spacing;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        spacing.contentPadding.left,
        spacing.formItemSpacing,
        spacing.contentPadding.right,
        spacing.contentPadding.bottom,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: spacing.formItemSpacing,
        crossAxisSpacing: spacing.formItemSpacing,
        childAspectRatio: 0.85,
      ),
      itemCount: definitions.length,
      itemBuilder: (context, index) {
        return _buildDefinitionCard(context, definitions[index]);
      },
    );
  }

  Widget _buildDefinitionCard(BuildContext context, ActivityDefinitionVO def) {
    final theme = Theme.of(context);
    final total = totalCounts[def.id] ?? 0;
    final myToday = myTodayCounts[def.id] ?? 0;
    final bgColor = Color(def.color);
    final hasLimit = def.maxDailyCount != null;
    final limitReached = hasLimit && myToday >= def.maxDailyCount!;
    final showProgress = hasLimit && def.maxDailyCount! > 0;

    return Stack(
      children: [
        // 卡片主体 —— 点击打卡
        Positioned.fill(
          child: GestureDetector(
            onTap: () => onCheckIn(def),
            child: Container(
              decoration: BoxDecoration(
                color: bgColor.withAlpha(28),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  // clay depth shadow stack
                  BoxShadow(
                    color: bgColor.withAlpha(20),
                    offset: const Offset(0, 4),
                    blurRadius: 8,
                  ),
                  BoxShadow(
                    color: bgColor.withAlpha(12),
                    offset: const Offset(0, 8),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: Column(
                children: [
                  const Spacer(),
                  // Emoji
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: bgColor.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(def.emoji,
                        style: theme.textTheme.headlineSmall),
                  ),
                  SizedBox(height: theme.spacing.listItemSpacing),
                  // Name
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(def.name,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(height: 6),
                  // Total count pill
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                    decoration: BoxDecoration(
                      color: bgColor.withAlpha(50),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('$total',
                        style: theme.textTheme.labelSmall?.copyWith(
                            color: bgColor, fontWeight: FontWeight.w800)),
                  ),
                  // Progress / limit
                  if (showProgress) ...[
                    SizedBox(height: theme.spacing.listItemSpacing),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value:
                              (myToday / def.maxDailyCount!).clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor: bgColor.withAlpha(25),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            limitReached ? bgColor : bgColor.withAlpha(170),
                          ),
                        ),
                      ),
                    ),
                    if (limitReached)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.block, size: 10, color: bgColor),
                            const SizedBox(width: 2),
                            Text(
                              L10nManager.l10n.activityLimitBadge,
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: bgColor, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const Spacer(),
                ],
              ),
            ),
          ),
        ),
        // 右上角 —— 详情入口（可见入口，避免依赖隐藏手势）
        Positioned(
          top: 0,
          right: 0,
          child: Tooltip(
            message: L10nManager.l10n.activityDetail,
            child: InkWell(
              onTap: () => onTapDetail(def),
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: bgColor.withAlpha(180),
                    ),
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
