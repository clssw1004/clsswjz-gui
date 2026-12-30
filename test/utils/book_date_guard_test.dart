import 'package:clsswjz_gui/enums/book_type.dart';
import 'package:clsswjz_gui/utils/book_date_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BookDateGuard', () {
    test('普通账本/未设置账本不限制日期', () {
      expect(
          BookDateGuard.isDateInBookYear(
              BookType.normal, null, '2020-01-01 00:00:00'),
          isTrue);
      expect(
          BookDateGuard.isDateInBookYear(
              null, null, '2020-01-01 00:00:00'),
          isTrue);
      expect(
          BookDateGuard.canCreateDate(
              BookType.normal, null, '1999-12-31 23:59:59'),
          isTrue);
      expect(BookDateGuard.firstDate(BookType.normal, null), isNull);
      expect(BookDateGuard.lastDate(null, null), isNull);
    });

    test('年度账本仅在年度内允许新增', () {
      expect(
          BookDateGuard.canCreateDate(
              BookType.yearly, 2026, '2026-01-01 00:00:00'),
          isTrue);
      expect(
          BookDateGuard.canCreateDate(
              BookType.yearly, 2026, '2026-12-31 23:59:59'),
          isTrue);
      expect(
          BookDateGuard.canCreateDate(
              BookType.yearly, 2026, '2025-12-31 23:59:59'),
          isFalse);
      expect(
          BookDateGuard.canCreateDate(
              BookType.yearly, 2026, '2027-01-01 00:00:00'),
          isFalse);
    });

    test('编辑：保留原日期或改到年度内允许；跨年改到其他自然年拒绝', () {
      // 同日期任意年份保持
      expect(
          BookDateGuard.canUpdateDate(BookType.yearly, 2026,
              '2024-05-01 10:00:00', '2024-05-01 10:00:00'),
          isTrue);
      // 年度内改日期允许
      expect(
          BookDateGuard.canUpdateDate(BookType.yearly, 2026,
              '2026-06-01 10:00:00', '2026-05-01 10:00:00'),
          isTrue);
      // 年度内改到年度外拒绝
      expect(
          BookDateGuard.canUpdateDate(BookType.yearly, 2026,
              '2027-01-01 10:00:00', '2026-05-01 10:00:00'),
          isFalse);
      // 历史超范围账目保持原年份允许（即使改了月日）
      expect(
          BookDateGuard.canUpdateDate(BookType.yearly, 2026,
              '2024-06-01 10:00:00', '2024-05-01 10:00:00'),
          isTrue);
      // 历史超范围账目改到另一个超范围年份拒绝
      expect(
          BookDateGuard.canUpdateDate(BookType.yearly, 2026,
              '2023-06-01 10:00:00', '2024-05-01 10:00:00'),
          isFalse);
    });

    test('日期选择器边界与默认日期收敛', () {
      expect(BookDateGuard.firstDate(BookType.yearly, 2026),
          DateTime(2026, 1, 1));
      expect(BookDateGuard.lastDate(BookType.yearly, 2026),
          DateTime(2026, 12, 31));
      expect(
          BookDateGuard.clampDate(BookType.yearly, 2026, DateTime(2025, 6, 1)),
          DateTime(2026, 1, 1));
      expect(
          BookDateGuard.clampDate(BookType.yearly, 2026, DateTime(2027, 6, 1)),
          DateTime(2026, 12, 31));
      expect(
          BookDateGuard.clampDate(BookType.yearly, 2026, DateTime(2026, 6, 1)),
          DateTime(2026, 6, 1));
      expect(BookDateGuard.clampDate(BookType.normal, null, DateTime(2027, 6, 1)),
          DateTime(2027, 6, 1));
    });
  });
}
