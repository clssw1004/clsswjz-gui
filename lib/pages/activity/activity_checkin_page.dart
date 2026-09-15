import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../manager/l10n_manager.dart';
import '../../models/vo/activity_definition_vo.dart';
import '../../providers/activity_checkin_provider.dart';
import '../../widgets/activity/activity_checkin_grid.dart';
import '../../widgets/activity/activity_checkin_sheet.dart';
import 'activity_def_edit_page.dart';
import 'activity_detail_page.dart';

class ActivityCheckinPage extends StatefulWidget {
  const ActivityCheckinPage({super.key});

  @override
  State<ActivityCheckinPage> createState() => _ActivityCheckinPageState();
}

class _ActivityCheckinPageState extends State<ActivityCheckinPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ActivityCheckinProvider>().loadAll();
    });
  }

  void _onTapDetail(ActivityDefinitionVO def) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ActivityDetailPage(definition: def),
      ),
    );
  }

  /// 点击卡片 → 打开打卡面板；确认后写库并给出反馈
  Future<void> _onCheckIn(ActivityDefinitionVO def) async {
    final provider = context.read<ActivityCheckinProvider>();
    final result = await ActivityCheckinSheet.show(
      context,
      definition: def,
      provider: provider,
    );
    // result 为 null 表示用户取消
    if (result == null || !mounted) return;

    final ok = await provider.checkIn(def.id, remark: result.remark);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? '${def.emoji} ${L10nManager.l10n.checkInSuccess}'
            : L10nManager.l10n.activityLimitReachedHint),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _navigateToCreate() async {
    final result = await Navigator.push<(String, String, int, int?)>(
      context,
      MaterialPageRoute(
        builder: (_) => const ActivityDefEditPage(),
      ),
    );
    if (result == null || !mounted) return;
    final (name, emoji, color, maxDailyCount) = result;
    await context
        .read<ActivityCheckinProvider>()
        .createDefinition(name: name, emoji: emoji, color: color, maxDailyCount: maxDailyCount);
  }

  Widget _buildStatsCard(
    ActivityCheckinProvider provider,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Container(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withAlpha(100),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withAlpha(10),
              offset: const Offset(0, 3),
              blurRadius: 6,
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
        child: Row(
          children: [
            _buildStatItem(
              icon: Icons.today_outlined,
              value: '${provider.todayTotal}',
              label: L10nManager.l10n.currentDay,
              color: colorScheme.primary,
              theme: theme,
            ),
            _buildDivider(colorScheme),
            _buildStatItem(
              icon: Icons.date_range_outlined,
              value: '${provider.weekTotal}',
              label: L10nManager.l10n.thisWeek,
              color: colorScheme.tertiary,
              theme: theme,
            ),
            _buildDivider(colorScheme),
            _buildStatItem(
              icon: Icons.auto_awesome_outlined,
              value: '${provider.totalAll}',
              label: L10nManager.l10n.cumulative,
              color: colorScheme.secondary,
              theme: theme,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
    required ThemeData theme,
  }) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 4),
          Text(value,
              style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold, color: color)),
          Text(label,
              style: theme.textTheme.labelSmall?.copyWith(
                  color: color.withAlpha(180))),
        ],
      ),
    );
  }

  Widget _buildDivider(ColorScheme colorScheme) {
    return Container(
      width: 1,
      height: 36,
      color: colorScheme.outlineVariant.withAlpha(80),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(L10nManager.l10n.activityCheckin),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: L10nManager.l10n.activityCreate,
            onPressed: _navigateToCreate,
          ),
        ],
      ),
      body: Consumer<ActivityCheckinProvider>(
        builder: (context, provider, _) {
          if (provider.loading && provider.definitions.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.definitions.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.emoji_events_outlined,
                      size: 64, color: colorScheme.outline.withAlpha(100)),
                  const SizedBox(height: 16),
                  Text(L10nManager.l10n.noActivityDefinitions,
                      style: theme.textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: _navigateToCreate,
                    icon: const Icon(Icons.add),
                    label: Text(L10nManager.l10n.createFirstActivity),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => provider.loadAll(),
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: _buildStatsCard(provider, theme, colorScheme),
                ),
                SliverToBoxAdapter(
                  child: ActivityCheckinGrid(
                    definitions: provider.definitions,
                    totalCounts: provider.totalCounts,
                    myTodayCounts: provider.myTodayCounts,
                    onCheckIn: _onCheckIn,
                    onTapDetail: _onTapDetail,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          L10nManager.l10n.activityCumulativeCheckIn(
                              provider.totalAll),
                          style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
