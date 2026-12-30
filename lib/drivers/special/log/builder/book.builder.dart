import 'dart:convert';

import 'package:drift/drift.dart' show Value;

import '../../../../database/database.dart';
import '../../../../database/tables/account_book_table.dart';
import '../../../../enums/business_type.dart';
import '../../../../enums/currency_symbol.dart';
import '../../../../enums/operate_type.dart';
import '../../../../manager/dao_manager.dart';
import '../../../../models/vo/user_book_vo.dart';
import 'builder.dart';

class BookCULog<T> extends LogBuilder<AccountBookTableCompanion, String> {
  BookCULog() : super() {
    doWith(BusinessType.book);
  }

  @override
  BookCULog inBook(String bookId) {
    super.inBook(bookId).target(bookId);
    return this;
  }

  @override
  Future<String> executeLog() async {
    if (operateType == OperateType.create) {
      await DaoManager.bookDao.insert(data!);
      inBook(data!.id.value);
      return data!.id.value;
    } else if (operateType == OperateType.update) {
      await DaoManager.bookDao.update(parentId!, data!);
    }
    return businessId!;
  }

  @override
  String data2Json() {
    if (data == null) return '';
    if (operateType == OperateType.delete) {
      return data!.toString();
    } else {
      return AccountBookTable.toJsonString(data as AccountBookTableCompanion);
    }
  }

  static BookCULog create(String who,
      {required String name,
      String? description,
      CurrencySymbol? currencySymbol = CurrencySymbol.cny,
      String? icon,
      String? defaultFundId,
      String? bookType,
      int? yearlyYear,
      double? openingCashBalance,
      double? closingCashBalance}) {
    return BookCULog().who(who).doCreate().withData(
        AccountBookTable.toCreateCompanion(who,
            name: name,
            description: description,
            currencySymbol: currencySymbol?.symbol ?? CurrencySymbol.cny.symbol,
            icon: icon,
            defaultFundId: defaultFundId,
            bookType: bookType,
            yearlyYear: yearlyYear,
            openingCashBalance: openingCashBalance,
            closingCashBalance: closingCashBalance)) as BookCULog;
  }

  static BookCULog update(String who, String bookId,
      {String? name,
      String? description,
      CurrencySymbol? currencySymbol,
      String? icon,
      String? defaultFundId,
      List<BookMemberVO>? members,
      Value<String?> bookType = const Value.absent(),
      Value<int?> yearlyYear = const Value.absent(),
      Value<double?> openingCashBalance = const Value.absent(),
      Value<double?> closingCashBalance = const Value.absent()}) {
    return BookCULog().inBook(bookId).doUpdate().who(who).withData(
        AccountBookTable.toUpdateCompanion(who,
            name: name,
            description: description,
            currencySymbol: currencySymbol?.symbol ?? CurrencySymbol.cny.symbol,
            icon: icon,
            defaultFundId: defaultFundId,
            bookType: bookType,
            yearlyYear: yearlyYear,
            openingCashBalance: openingCashBalance,
            closingCashBalance: closingCashBalance)) as BookCULog;
  }

  static BookCULog fromLog(LogSync log) {
    return (OperateType.fromCode(log.operateType) == OperateType.create
        ? BookCULog.fromCreateLog(log)
        : BookCULog.fromUpdateLog(log));
  }

  static BookCULog fromCreateLog(LogSync log) {
    final Map<String, dynamic> data =
        jsonDecode(log.operateData) as Map<String, dynamic>;
    // isRemoved 是本地私有标记（不同步），日志数据不含该字段；
    // 同步下来的账本从未被本地移出过，缺失时默认 false（可见）。
    data['isRemoved'] ??= false;
    return BookCULog().who(log.operatorId).doCreate().withData(
            AccountBook.fromJson(data).toCompanion(true))
        as BookCULog;
  }

  static BookCULog fromUpdateLog(LogSync log) {
    Map<String, dynamic> data = jsonDecode(log.operateData);
    double? toDouble(dynamic v) => v == null ? null : (v as num).toDouble();
    return BookCULog.update(log.operatorId, log.parentId,
        name: data['name'],
        description: data['description'],
        currencySymbol: data['currencySymbol'] == null
            ? null
            : CurrencySymbol.fromSymbol(data['currencySymbol']),
        icon: data['icon'],
        defaultFundId: data['defaultFundId'],
        bookType: data.containsKey('bookType')
            ? Value<String?>(data['bookType'] as String?)
            : const Value.absent(),
        yearlyYear: data.containsKey('yearlyYear')
            ? Value<int?>(data['yearlyYear'] as int?)
            : const Value.absent(),
        openingCashBalance: data.containsKey('openingCashBalance')
            ? Value<double?>(toDouble(data['openingCashBalance']))
            : const Value.absent(),
        closingCashBalance: data.containsKey('closingCashBalance')
            ? Value<double?>(toDouble(data['closingCashBalance']))
            : const Value.absent());
  }
}

class BookDLog extends DeleteLog {
  BookDLog() : super() {
    doWith(BusinessType.book);
  }

  @override
  Future<void> executeLog() async {
    await DaoManager.attachmentDao.deleteByBook(businessId!);
    await DaoManager.categoryDao.deleteByBook(businessId!);
    await DaoManager.shopDao.deleteByBook(businessId!);
    await DaoManager.noteDao.deleteByBook(businessId!);
    await DaoManager.symbolDao.deleteByBook(businessId!);
    await DaoManager.relbookUserDao.deleteByBook(businessId!);
    await DaoManager.itemDao.deleteByBook(businessId!);
    await DaoManager.bookDao.delete(businessId!);
  }

  static BookDLog delete(String who, String bookId) {
    return BookDLog().who(who).inBook(bookId).target(bookId) as BookDLog;
  }

  static BookDLog fromLog(LogSync log) {
    return BookDLog()
        .who(log.operatorId)
        .inBook(log.parentId)
        .target(log.businessId) as BookDLog;
  }
}
