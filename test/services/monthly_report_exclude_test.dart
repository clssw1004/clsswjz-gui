import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
import 'package:clsswjz_gui/manager/database_manager.dart';
import 'package:clsswjz_gui/services/monthly_report_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late String bookId;
  late MonthlyReportService service;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    DatabaseManager.setDbForTest(db);
    service = MonthlyReportService();
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: 'book',
          currencySymbol: '¥',
        ));
    bookId = (await db.select(db.accountBookTable).getSingle()).id;

    Future<void> add(double amount, AccountItemType type, String date,
        {bool exclude = false}) {
      return db
          .into(db.accountItemTable)
          .insert(AccountItemTable.toCreateCompanion(
            'u1',
            bookId,
            amount: amount,
            type: type,
            accountDate: date,
            excludeFromStats: exclude,
          ));
    }

    await add(-120, AccountItemType.expense, '2026-03-05 10:00:00');
    await add(500, AccountItemType.income, '2026-03-06 10:00:00');
    await add(-999, AccountItemType.expense, '2026-03-07 10:00:00',
        exclude: true);
    await add(888, AccountItemType.income, '2026-03-08 10:00:00', exclude: true);
  });

  tearDown(() async {
    await db.close();
  });

  test('月报汇总与分类统计排除不计入收支账目', () async {
    final report = await service.buildReport(bookId, 2026, 3);
    expect(report, isNotNull);
    expect(report!.summary.totalIncome, 500);
    expect(report.summary.totalExpense, -120);
    // 笔数：仅 1 笔支出（排除的支出不计）
    expect(report.itemCount, 1);
    final all = report.categoryExpenses.fold<int>(0, (s, c) => s + c.count);
    expect(all, 1);
  });
}
