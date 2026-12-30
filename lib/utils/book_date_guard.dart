import '../enums/book_type.dart';

/// 年度账本日期限制工具
class BookDateGuard {
  BookDateGuard._();

  /// 年度账本返回有效年份；普通账本/未设置账本返回 null
  static int? bookYear(BookType? bookType, int? yearlyYear) {
    if (bookType != BookType.yearly) return null;
    return yearlyYear;
  }

  /// 日期是否在年度账本允许范围内（普通账本恒为 true）
  static bool isDateInBookYear(
      BookType? bookType, int? yearlyYear, String accountDate) {
    final year = bookYear(bookType, yearlyYear);
    if (year == null) return true;
    if (accountDate.length < 4) return true;
    return accountDate.substring(0, 4) == year.toString().padLeft(4, '0');
  }

  /// 新增账目校验：年度账本内日期必须属于该自然年
  static bool canCreateDate(
      BookType? bookType, int? yearlyYear, String accountDate) {
    return isDateInBookYear(bookType, yearlyYear, accountDate);
  }

  /// 编辑账目校验：仅当日期被改到另一个自然年时拒绝；
  /// 保留原日期、改到年度内、或历史超范围账目保持原年份均允许
  static bool canUpdateDate(BookType? bookType, int? yearlyYear,
      String newDate, String oldDate) {
    if (newDate == oldDate) return true;
    if (isDateInBookYear(bookType, yearlyYear, newDate)) return true;
    if (newDate.length < 4 || oldDate.length < 4) return true;
    return newDate.substring(0, 4) == oldDate.substring(0, 4);
  }

  /// 日期选择器下界（普通账本返回 null）
  static DateTime? firstDate(BookType? bookType, int? yearlyYear) {
    final year = bookYear(bookType, yearlyYear);
    return year == null ? null : DateTime(year, 1, 1);
  }

  /// 日期选择器上界（普通账本返回 null）
  static DateTime? lastDate(BookType? bookType, int? yearlyYear) {
    final year = bookYear(bookType, yearlyYear);
    return year == null ? null : DateTime(year, 12, 31);
  }

  /// 将日期收敛到年度范围内（普通账本原样返回）
  static DateTime clampDate(
      BookType? bookType, int? yearlyYear, DateTime date) {
    final year = bookYear(bookType, yearlyYear);
    if (year == null) return date;
    if (date.year < year) return DateTime(year, 1, 1);
    if (date.year > year) return DateTime(year, 12, 31);
    return date;
  }
}
