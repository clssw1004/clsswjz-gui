import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../manager/l10n_manager.dart';
import '../../models/vo/activity_definition_vo.dart';
import '../../providers/activity_checkin_provider.dart';

/// 打卡确认面板 —— 弹动 Emoji + 飞出的 +1。
///
/// 通过 [show] 以底部弹窗形式打开。用户在弹窗内**轻点 Emoji 确认打卡**，
/// 弹窗自身不写库，只返回用户确认的结果，由调用方执行
/// [ActivityCheckinProvider.checkIn] 并给出反馈，避免弹窗关闭后无法展示提示。
///
/// 使用示例：
/// ```dart
/// final result = await ActivityCheckinSheet.show(
///   context,
///   definition: def,
///   provider: provider,
/// );
/// if (result == null) return; // 用户取消
/// final ok = await provider.checkIn(def.id, remark: result.remark);
/// ```
class ActivityCheckinSheet extends StatefulWidget {
  /// 活动定义
  final ActivityDefinitionVO definition;

  /// 活动主题色（由定义色派生）
  final Color bgColor;

  /// 打卡数据源，用于展示今日/累计次数与每日上限校验
  final ActivityCheckinProvider provider;

  const ActivityCheckinSheet({
    super.key,
    required this.definition,
    required this.bgColor,
    required this.provider,
  });

  /// 打开打卡面板。
  ///
  /// 返回 `null` 表示用户取消；返回记录表示用户已确认打卡，
  /// 其中 `remark` 为备注（未填写时为 null）。
  static Future<({String? remark})?> show(
    BuildContext context, {
    required ActivityDefinitionVO definition,
    required ActivityCheckinProvider provider,
  }) {
    return showModalBottomSheet<({String? remark})>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ActivityCheckinSheet(
        definition: definition,
        bgColor: Color(definition.color),
        provider: provider,
      ),
    );
  }

  @override
  State<ActivityCheckinSheet> createState() => _ActivityCheckinSheetState();
}

class _ActivityCheckinSheetState extends State<ActivityCheckinSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _bounceAnim;
  double _floatY = 0;
  double _floatOpacity = 0;

  /// 单次弹窗内只允许确认一次，防止连点重复打卡
  bool _confirmed = false;

  final _remarkController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _bounceAnim = Tween<double>(begin: 1.0, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  /// 是否已达本人今日上限
  bool get _isLimitReached {
    final limit = widget.definition.maxDailyCount;
    return limit != null &&
        widget.provider.myTodayCountOf(widget.definition.id) >= limit;
  }

  /// 在活动色上取对比色作为前景，保证文字可读
  Color get _onBgColor =>
      ThemeData.estimateBrightnessForColor(widget.bgColor) == Brightness.dark
          ? Colors.white
          : Colors.black87;

  /// 确认打卡：先播放动画，再把结果交回调用方
  Future<void> _confirm() async {
    if (_confirmed) return;
    if (_isLimitReached) {
      // 弹窗底部已有明确文案说明上限，这里补充触感反馈
      HapticFeedback.heavyImpact();
      return;
    }
    _confirmed = true;

    setState(() {
      _bounceAnim =
          Tween<double>(begin: 0.8, end: 1.3).animate(_controller);
    });
    _controller.value = 0.0;
    await _controller.forward();
    if (!mounted) return;
    HapticFeedback.heavyImpact();

    setState(() {
      _floatY = 0;
      _floatOpacity = 1;
    });
    for (int i = 0; i < 10; i++) {
      await Future.delayed(const Duration(milliseconds: 30));
      if (!mounted) return;
      setState(() {
        _floatY = -20 - (i * 8);
        _floatOpacity = 1 - (i * 0.1);
      });
    }

    if (!mounted) return;
    final remark = _remarkController.text.trim();
    Navigator.pop(context, (remark: remark.isNotEmpty ? remark : null));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = widget.definition;
    final bgColor = widget.bgColor;
    final myToday = widget.provider.myTodayCountOf(def.id);
    final totalCount = widget.provider.totalCountOf(def.id);
    final limitReached = _isLimitReached;
    final l10n = L10nManager.l10n;
    final screenH = MediaQuery.of(context).size.height;
    final screenW = MediaQuery.of(context).size.width;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: screenH * 0.65),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 拖拽手柄
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.onSurfaceVariant.withAlpha(50),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Emoji —— 轻点确认打卡
          Semantics(
            button: true,
            label: l10n.tapToCheckIn,
            child: GestureDetector(
              onTap: _confirm,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      final scale = 1 + (1 - _controller.value) * 0.2;
                      return Transform.scale(
                        scale: scale,
                        child: Container(
                          width: screenW * 0.28,
                          height: screenW * 0.28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: bgColor.withAlpha(25),
                            boxShadow: [
                              BoxShadow(
                                color: bgColor.withAlpha(25),
                                offset: const Offset(0, 4),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  AnimatedBuilder(
                    animation: _bounceAnim,
                    builder: (context, child) => Transform.scale(
                      scale: _bounceAnim.value,
                      child: Text(
                        def.emoji,
                        style: theme.textTheme.displayMedium,
                      ),
                    ),
                  ),
                  if (limitReached)
                    Positioned(
                      bottom: 2,
                      right: -screenW * 0.02,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.error,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.block,
                                size: 12,
                                color: theme.colorScheme.onError),
                            const SizedBox(width: 3),
                            Text(
                              l10n.activityLimitBadge,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onError,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_floatOpacity > 0)
                    Positioned(
                      top: 0,
                      child: Transform.translate(
                        offset: Offset(0, _floatY),
                        child: Opacity(
                          opacity: _floatOpacity,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: bgColor,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '+1',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: _onBgColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 名称
          Text(
            def.name,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          // 次数
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: bgColor.withAlpha(25),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${l10n.currentDay} $myToday'
                      '${def.maxDailyCount != null ? ' / ${def.maxDailyCount}' : ''}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: bgColor, fontWeight: FontWeight.w600),
                    ),
                    if (limitReached) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.check_circle,
                          size: 14, color: theme.colorScheme.error),
                    ],
                  ],
                ),
                Text(
                  l10n.activityCumulative(totalCount),
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: bgColor.withAlpha(150)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 备注输入
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: TextField(
              controller: _remarkController,
              decoration: InputDecoration(
                hintText: l10n.remarkHint,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: bgColor.withAlpha(50)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: bgColor.withAlpha(120)),
                ),
              ),
              style: theme.textTheme.bodySmall,
              maxLines: 1,
              textInputAction: TextInputAction.done,
            ),
          ),
          const SizedBox(height: 12),

          // 提示
          Text(
            limitReached ? l10n.activityLimitReachedHint : l10n.tapToCheckIn,
            style: theme.textTheme.bodySmall?.copyWith(
              color: limitReached
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant.withAlpha(120),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
