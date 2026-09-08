import 'package:flutter/material.dart';

/// 通用新增按钮（FloatingActionButton）。
///
/// 不传 [label] 时为标准圆形 FAB，传入时为扩展样式（图标+文字）。
/// 通过 [tooltip] 提供无障碍提示。
class CommonAddButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String? label;
  final String? tooltip;
  final bool mini;

  const CommonAddButton({
    super.key,
    this.onPressed,
    this.label,
    this.tooltip,
    this.mini = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (label != null) {
      return FloatingActionButton.extended(
        onPressed: onPressed,
        tooltip: tooltip,
        backgroundColor: cs.primaryContainer,
        foregroundColor: cs.onPrimaryContainer,
        elevation: 1,
        highlightElevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        label: Text(
          label!,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        icon: const Icon(Icons.add_rounded, size: 20),
      );
    }

    return FloatingActionButton(
      onPressed: onPressed,
      tooltip: tooltip,
      mini: mini,
      backgroundColor: cs.primaryContainer,
      foregroundColor: cs.onPrimaryContainer,
      elevation: 1,
      highlightElevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Icon(Icons.add_rounded, size: 24),
    );
  }
}
