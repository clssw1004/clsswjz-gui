import 'dart:convert';

import 'package:drift/drift.dart';
import '../../utils/date_util.dart';
import '../../utils/id_util.dart';
import '../../utils/map_util.dart';
import '../database.dart';
import 'base_table.dart';

@DataClassName('AccountBook')
class AccountBookTable extends BaseBusinessTable {
  TextColumn get name => text().named('name')();
  TextColumn get description => text().nullable().named('description')();
  TextColumn get currencySymbol =>
      text().named('currency_symbol').withDefault(const Constant('¥'))();
  /// 默认资金账户(无特殊作用，新增账目时默认选中的账户)
  TextColumn get defaultFundId => text().nullable().named('default_fund_id')();
  TextColumn get icon => text().nullable().named('icon')();
  /// 本地私有标记：账本被移出后暂停同步+隐藏（不删除本地数据）。不同步。
  BoolColumn get isRemoved =>
      boolean().named('is_removed').withDefault(const Constant(false))();
  /// 账本类型：NORMAL / YEARLY；null 表示历史账本尚未设置（仅可设置一次）
  TextColumn get bookType => text().nullable().named('book_type')();
  /// 年度账本的自然年度（如 2026），仅 YEARLY 使用
  IntColumn get yearlyYear => integer().nullable().named('yearly_year')();
  /// 起始现金净值，仅 YEARLY 使用（可为负）
  RealColumn get openingCashBalance =>
      real().nullable().named('opening_cash_balance')();
  /// 结束现金净值，仅 YEARLY 使用（可为负）
  RealColumn get closingCashBalance =>
      real().nullable().named('closing_cash_balance')();

  static AccountBookTableCompanion toUpdateCompanion(
    String who, {
    String? name,
    String? description,
    String? currencySymbol,
    String? icon,
    String? defaultFundId,
    Value<String?> bookType = const Value.absent(),
    Value<int?> yearlyYear = const Value.absent(),
    Value<double?> openingCashBalance = const Value.absent(),
    Value<double?> closingCashBalance = const Value.absent(),
  }) {
    return AccountBookTableCompanion(
      updatedBy: Value(who),
      updatedAt: Value(DateUtil.now()),
      name: Value.absentIfNull(name),
      description: Value.absentIfNull(description),
      icon: Value.absentIfNull(icon),
      defaultFundId: Value.absentIfNull(defaultFundId),
      currencySymbol: Value.absentIfNull(currencySymbol),
      bookType: bookType,
      yearlyYear: yearlyYear,
      openingCashBalance: openingCashBalance,
      closingCashBalance: closingCashBalance,
      createdBy: const Value.absent(),
      createdAt: const Value.absent(),
    );
  }

  static AccountBookTableCompanion toCreateCompanion(String who,
          {required String name,
          String? description,
          required String currencySymbol,
          String? icon,
          String? defaultFundId,
          String? bookType,
          int? yearlyYear,
          double? openingCashBalance,
          double? closingCashBalance}) =>
      AccountBookTableCompanion(
        id: Value(IdUtil.genId()),
        name: Value(name),
        description: Value.absentIfNull(description),
        currencySymbol: Value(currencySymbol),
        icon: Value.absentIfNull(icon),
        defaultFundId: Value.absentIfNull(defaultFundId),
        bookType: Value.absentIfNull(bookType),
        yearlyYear: Value.absentIfNull(yearlyYear),
        openingCashBalance: Value.absentIfNull(openingCashBalance),
        closingCashBalance: Value.absentIfNull(closingCashBalance),
        createdBy: Value(who),
        createdAt: Value(DateUtil.now()),
        updatedBy: Value(who),
        updatedAt: Value(DateUtil.now()),
      );

  static void _setIfPresentAllowingNull(
      Map<String, dynamic> map, String key, Value<dynamic> value) {
    if (value.present) {
      map[key] = value.value;
    }
  }

  static String toJsonString(AccountBookTableCompanion companion) {
    final Map<String, dynamic> map = {};
    MapUtil.setIfPresent(map, 'id', companion.id);
    MapUtil.setIfPresent(map, 'createdAt', companion.createdAt);
    MapUtil.setIfPresent(map, 'createdBy', companion.createdBy);
    MapUtil.setIfPresent(map, 'updatedAt', companion.updatedAt);
    MapUtil.setIfPresent(map, 'updatedBy', companion.updatedBy);
    MapUtil.setIfPresent(map, 'name', companion.name);
    MapUtil.setIfPresent(map, 'description', companion.description);
    MapUtil.setIfPresent(map, 'currencySymbol', companion.currencySymbol);
    MapUtil.setIfPresent(map, 'icon', companion.icon);
    MapUtil.setIfPresent(map, 'defaultFundId', companion.defaultFundId);
    _setIfPresentAllowingNull(map, 'bookType', companion.bookType);
    _setIfPresentAllowingNull(map, 'yearlyYear', companion.yearlyYear);
    _setIfPresentAllowingNull(
        map, 'openingCashBalance', companion.openingCashBalance);
    _setIfPresentAllowingNull(
        map, 'closingCashBalance', companion.closingCashBalance);
    return jsonEncode(map);
  }
}
