import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
import 'package:clsswjz_gui/manager/database_manager.dart';
import 'package:clsswjz_gui/services/statistic_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late String bookId;
  final service = StatisticService();

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    DatabaseManager.setDbForTest(db);
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: 'book',
          currencySymbol: '¥',
        ));
    bookId = (await db.select(db.accountBookTable).getSingle()).id;

    Future<void> add(double amount, AccountItemType type, String date,
        {bool exclude = false, String? category}) {
      return db
          .into(db.accountItemTable)
          .insert(AccountItemTable.toCreateCompanion(
            'u1',
            bookId,
            amount: amount,
            type: type,
            accountDate: date,
            categoryCode: category,
            excludeFromStats: exclude,
          ));
    }

    final now = DateTime.now();
    final monthDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-10 10:00:00';
    final todayDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} 12:00:00';

    await add(-100, AccountItemType.expense, monthDate, category: 'C1');
    await add(300, AccountItemType.income, monthDate, category: 'C2');
    await add(-50, AccountItemType.expense, todayDate, category: 'C1');

    // 被排除的账目
    await add(-888, AccountItemType.expense, monthDate,
        exclude: true, category: 'C1');
    await add(999, AccountItemType.income, monthDate,
        exclude: true, category: 'C2');
    await add(-777, AccountItemType.expense, todayDate,
        exclude: true, category: 'C1');
  });

  tearDown(() async {
    await db.close();
  });

  test('getAllTimeStatistic 不计入被排除账目', () async {
    final result = await service.getAllTimeStatistic(bookId);
    expect(result.data!.income, 300);
    expect(result.data!.expense, -150);
    expect(result.data!.balance, 150);
  });

  test('getCurrentMonthStatistic 不计入被排除账目', () async {
    final result = await service.getCurrentMonthStatistic(bookId);
    expect(result.data!.income, 300);
    expect(result.data!.expense, -150);
  });

  test('getLastDayStatistic 不计入被排除账目', () async {
    final result = await service.getLastDayStatistic(bookId);
    expect(result.data!.expense, -50);
    expect(result.data!.income, 0);
  });

  test('statisticGroupByCategory 不计入被排除账目', () async {
    final result = await service.statisticGroupByCategory(bookId);
    final groups = result.data!;
    final expense =
        groups.firstWhere((g) => g.itemType == AccountItemType.expense);
    final income =
        groups.firstWhere((g) => g.itemType == AccountItemType.income);
    expect(expense.categoryGroupList.fold<double>(0, (s, c) => s + c.amount),
        -150);
    expect(income.categoryGroupList.fold<double>(0, (s, c) => s + c.amount),
        300);
    expect(
        expense.categoryGroupList
            .firstWhere((c) => c.categoryCode == 'C1')
            .count,
        2);
  });

  test('getCurrentMonthDailyStatistic / User / Project 不计入被排除账目', () async {
    final daily = await service.getCurrentMonthDailyStatistic(bookId);
    final sum = daily.data!.fold<double>(0, (s, d) => s + d.income + d.expense);
    expect(sum, 150);

    final userMonthly = await service.getCurrentMonthUserStatistic(bookId);
    final u = userMonthly.data!.firstWhere((e) => e.userId == 'u1');
    expect(u.income, 300);
    expect(u.expense, -150);
    expect(u.count, 3);

    final projectMonthly = await service.getCurrentMonthProjectStatistic(bookId);
    expect(projectMonthly.data, isEmpty);
  });
}
