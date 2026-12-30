import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
import 'package:clsswjz_gui/enums/book_type.dart';
import 'package:clsswjz_gui/manager/database_manager.dart';
import 'package:clsswjz_gui/services/account_book_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  final service = AccountBookService();

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    DatabaseManager.setDbForTest(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('validateBookTypeFields: 历史账本可设置一次类型与年份', () {
    expect(
      AccountBookService.validateBookTypeFields(
        existingBookType: null,
        existingYearlyYear: null,
        newBookType: 'YEARLY',
        newYearlyYear: 2026,
      ),
      isNull,
    );
    expect(
      AccountBookService.validateBookTypeFields(
        existingBookType: null,
        existingYearlyYear: null,
        newBookType: 'NORMAL',
      ),
      isNull,
    );
    expect(
      AccountBookService.validateBookTypeFields(
        existingBookType: null,
        existingYearlyYear: null,
        newBookType: 'YEARLY',
      ),
      isNotNull,
    );
    expect(
      AccountBookService.validateBookTypeFields(
        existingBookType: null,
        existingYearlyYear: null,
        newBookType: 'YEARLY',
        newYearlyYear: 1800,
      ),
      isNotNull,
    );
  });

  test('validateBookTypeFields: 已设置后类型与年份锁定', () {
    expect(
      AccountBookService.validateBookTypeFields(
        existingBookType: 'YEARLY',
        existingYearlyYear: 2026,
        newBookType: 'NORMAL',
      ),
      isNotNull,
    );
    expect(
      AccountBookService.validateBookTypeFields(
        existingBookType: 'YEARLY',
        existingYearlyYear: 2026,
        newBookType: 'YEARLY',
        newYearlyYear: 2027,
      ),
      isNotNull,
    );
    // 同类型同年份（仅编辑净值）允许
    expect(
      AccountBookService.validateBookTypeFields(
        existingBookType: 'YEARLY',
        existingYearlyYear: 2026,
        newBookType: 'YEARLY',
        newYearlyYear: 2026,
      ),
      isNull,
    );
    // 不传类型（只改名称）允许
    expect(
      AccountBookService.validateBookTypeFields(
        existingBookType: 'YEARLY',
        existingYearlyYear: 2026,
      ),
      isNull,
    );
  });

  test('getCurrentCashBalance: 起始值 + 未排除账目金额之和', () async {
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: '年度账本',
          currencySymbol: '¥',
          bookType: BookType.yearly.code,
          yearlyYear: 2026,
          openingCashBalance: 1000,
        ));
    final book = await db.select(db.accountBookTable).getSingle();

    Future<void> insertItem(double amount, {bool exclude = false}) {
      return db
          .into(db.accountItemTable)
          .insert(AccountItemTable.toCreateCompanion(
            'u1',
            book.id,
            amount: amount,
            type: amount < 0 ? AccountItemType.expense : AccountItemType.income,
            accountDate: '2026-03-01 10:00:00',
            excludeFromStats: exclude,
          ));
    }

    await insertItem(-200);
    await insertItem(500);
    await insertItem(-999, exclude: true); // 排除，不计入

    expect(await service.getCurrentCashBalance(book.id), 1300);
  });

  test('getCurrentCashBalance: 起始值为空按 0 计算', () async {
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: '年度账本2',
          currencySymbol: '¥',
          bookType: BookType.yearly.code,
          yearlyYear: 2026,
        ));
    final book = await db.select(db.accountBookTable).getSingle();
    await db.into(db.accountItemTable).insert(AccountItemTable.toCreateCompanion(
          'u1',
          book.id,
          amount: 80,
          type: AccountItemType.income,
          accountDate: '2026-01-01 09:00:00',
        ));
    expect(await service.getCurrentCashBalance(book.id), 80);
  });
}
