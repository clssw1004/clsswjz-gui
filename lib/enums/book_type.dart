/// 账本类型
enum BookType {
  /// 普通账本
  normal('NORMAL'),

  /// 年度账本
  yearly('YEARLY');

  final String code;
  const BookType(this.code);

  /// null 表示历史账本未设置；未知值同样返回 null
  static BookType? fromCode(String? code) {
    if (code == null) return null;
    for (final type in BookType.values) {
      if (type.code == code) return type;
    }
    return null;
  }
}
