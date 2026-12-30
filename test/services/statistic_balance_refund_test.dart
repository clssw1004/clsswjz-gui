import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
import 'package:clsswjz_gui/manager/database_manager.dart';
import 'package:clsswjz_gui/services/account_book_service.dart';
import 'package:clsswjz_gui/services/statistic_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late String bookId;
  final statisticService = StatisticService();
  final accountBookService = AccountBookService();

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    DatabaseManager.setDbForTest(db);
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: '年度账本',
          currencySymbol: '¥',
          bookType: 'YEARLY',
          yearlyYear: DateTime.now().year,
          openingCashBalance: 1000,
        ));
    bookId = (await db.select(db.accountBookTable).getSingle()).id;

    final now = DateTime.now();
    // 基础账目避开今天，保证「最近一天」只有今天的退款账目
    final baseDay = now.day == 5 ? 6 : 5;
    final monthDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${baseDay.toString().padLeft(2, '0')} 10:00:00';
    final todayDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} 12:00:00';

    Future<AccountItem> add(double amount, AccountItemType type, String date,
        {String? source, String? sourceId, bool exclude = false}) async {
      final c = AccountItemTable.toCreateCompanion(
        'u1',
        bookId,
        amount: amount,
        type: type,
        accountDate: date,
        source: source,
        sourceId: sourceId,
        excludeFromStats: exclude,
      );
      await db.into(db.accountItemTable).insert(c);
      return (await (db.select(db.accountItemTable)
            ..where((t) => t.id.equals(c.id.value)))
          .getSingle());
    }

    await add(200, AccountItemType.income, monthDate);
    await add(-80, AccountItemType.expense, monthDate);
    // 转账（债务/转账）账目：影响实时现金净值，但不计入统计收支
    await add(1000, AccountItemType.transfer, monthDate);
    // 被排除的账目：两边都不计入
    await add(500, AccountItemType.income, monthDate, exclude: true);

    // 今天发生退款（收入型，source 指向原支出）
    final expense = await (db.select(db.accountItemTable)
          ..where((t) => t.type.equals(AccountItemType.expense.code)))
        .getSingle();
    await add(30, AccountItemType.income, todayDate,
        source: 'item', sourceId: expense.id);
  });

  tearDown(() async {
    await db.close();
  });

  test('全部时间结余不重复计算退款', () async {
    final result = await statisticService.getAllTimeStatistic(bookId);
    final data = result.data!;
    expect(data.income, 230); // 200 收入 + 30 退款
    expect(data.expense, -80);
    expect(data.balance, 150); // 230 - 80，不再额外 +30
  });

  test('本月结余不重复计算退款', () async {
    final result = await statisticService.getCurrentMonthStatistic(bookId);
    final data = result.data!;
    expect(data.balance, 150);
  });

  test('最近一天结余不重复计算退款', () async {
    final result = await statisticService.getLastDayStatistic(bookId);
    final data = result.data!;
    // 最近一天仅有 30 退款（收入），结余应为 30 而非 60
    expect(data.income, 30);
    expect(data.expense, 0);
    expect(data.balance, 30);
  });

  test('每日统计结余不重复计算退款', () async {
    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final result = await statisticService.getCurrentMonthDailyStatistic(bookId);
    final today = result.data!.firstWhere((d) => d.date == todayStr);
    expect(today.income, 30);
    expect(today.expense, 0);
    expect(today.balance, 30);
  });

  test('实时现金净值 = 起始 + 统计结余 + 转账类账目合计（排除不计入收支）', () async {
    final cash = await accountBookService.getCurrentCashBalance(bookId);
    final allTime = (await statisticService.getAllTimeStatistic(bookId)).data!;

    // 1000 + (200 - 80 + 1000 + 30) = 2150；排除账目 500 不计
    expect(cash, 2150);
    // 差额恰为转账类账目合计 1000
    expect(cash - (1000 + allTime.balance), 1000);
  });
}
