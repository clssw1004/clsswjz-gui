import 'package:flutter_test/flutter_test.dart';
import 'package:clsswjz_gui/models/dto/ui_config_dto.dart';

void main() {
  group('UiConfigDTO.itemTabComponentOrder 迁移', () {
    test('无保存顺序时返回默认顺序', () {
      final config = UiConfigDTO.fromJsonString('{}');

      expect(config.itemTabComponentOrder, contains('activity_stats'));
      expect(config.itemTabComponentOrder, contains('period_status'));
      // activity_stats 紧随 activity_recent 之后
      expect(
        config.itemTabComponentOrder.indexOf('activity_stats'),
        config.itemTabComponentOrder.indexOf('activity_recent') + 1,
      );
    });

    test('已迁移用户（含 period_status 但无 activity_stats）仍能拿到新 key', () {
      // 这是修复前的 bug：老逻辑遇到 period_status 就整体早退，
      // 导致后续新增的 activity_stats 永远不会被回填。
      final config = UiConfigDTO.fromJsonString(
        '{"itemTabComponentOrder": ["daily_bar","period_status","debt"]}',
      );

      expect(config.itemTabComponentOrder, contains('activity_stats'));
      // period_status 不应被重复插入
      expect(
        config.itemTabComponentOrder.where((k) => k == 'period_status').length,
        1,
      );
    });

    test('activity_stats 插入到 activity_recent 之后，保留用户排序', () {
      final config = UiConfigDTO.fromJsonString(
        '{"itemTabComponentOrder": ["debt","activity_recent","period_status"]}',
      );

      expect(
        config.itemTabComponentOrder,
        ['debt', 'activity_recent', 'activity_stats', 'period_status'],
      );
    });

    test('两个 key 都缺失时都各自回填，且不重复', () {
      final config = UiConfigDTO.fromJsonString(
        '{"itemTabComponentOrder": ["daily_bar","debt"]}',
      );

      final order = config.itemTabComponentOrder;
      expect(order.where((k) => k == 'period_status').length, 1);
      expect(order.where((k) => k == 'activity_stats').length, 1);
      expect(order, contains('daily_bar'));
      expect(order, contains('debt'));
    });
  });

  group('UiConfigDTO.itemTabShowActivityStats', () {
    test('默认为开启', () {
      expect(
        UiConfigDTO.fromJsonString('{}').itemTabShowActivityStats,
        isTrue,
      );
    });

    test('JSON 往返保持关闭状态', () {
      final config = UiConfigDTO.fromJsonString(
        '{"itemTabShowActivityStats": false}',
      );
      expect(config.itemTabShowActivityStats, isFalse);

      final roundTripped =
          UiConfigDTO.fromJsonString(UiConfigDTO.toJsonString(config));
      expect(roundTripped.itemTabShowActivityStats, isFalse);
    });

    test('copyWith 可单独切换且不影响其他字段', () {
      final config = UiConfigDTO.fromJsonString('{}');
      final updated = config.copyWith(itemTabShowActivityStats: false);

      expect(updated.itemTabShowActivityStats, isFalse);
      expect(updated.itemTabShowPeriodStatus, config.itemTabShowPeriodStatus);
      expect(updated.itemTabComponentOrder, config.itemTabComponentOrder);
      expect(updated.activityStatsDefIds, config.activityStatsDefIds);
    });
  });

  group('UiConfigDTO.activityStatsDefIds', () {
    test('默认空列表', () {
      expect(UiConfigDTO.fromJsonString('{}').activityStatsDefIds, isEmpty);
    });

    test('JSON 往返保持', () {
      const ids = ['def-1', 'def-2', 'def-3'];
      final config =
          UiConfigDTO.fromJsonString('{"activityStatsDefIds": ["def-1","def-2","def-3"]}');
      expect(config.activityStatsDefIds, ids);

      final roundTripped =
          UiConfigDTO.fromJsonString(UiConfigDTO.toJsonString(config));
      expect(roundTripped.activityStatsDefIds, ids);
    });

    test('copyWith 可更新为其他列表', () {
      final config = UiConfigDTO.fromJsonString('{}');
      final updated = config.copyWith(activityStatsDefIds: const ['def-9']);
      expect(updated.activityStatsDefIds, ['def-9']);
      // 其他字段不受影响
      expect(updated.itemTabComponentOrder, config.itemTabComponentOrder);
    });
  });
}
