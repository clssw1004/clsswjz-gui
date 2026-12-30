import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/drivers/special/log.data_driver.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
import 'package:clsswjz_gui/enums/book_type.dart';
import 'package:clsswjz_gui/manager/database_manager.dart';
import 'package:clsswjz_gui/manager/service_manager.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  final driver = LogDataDriver();

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    DatabaseManager.setDbForTest(db);
    await ServiceManager.init();
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: '年度',
          currencySymbol: '¥',
          bookType: BookType.yearly.code,
          yearlyYear: 2026,
        ));
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> bookId() async =>
      (await db.select(db.accountBookTable).getSingle()).id;

  test('年度账本内新增年度外的账目被拒绝，年度内允许', () async {
    final id = await bookId();
    final outside = await driver.createItem('u1', id,
        amount: -10,
        type: AccountItemType.expense,
        accountDate: '2025-12-31 23:59:59');
    expect(outside.ok, isFalse);

    final inside = await driver.createItem('u1', id,
        amount: -10,
        type: AccountItemType.expense,
        accountDate: '2026-01-01 00:00:00');
    expect(inside.ok, isTrue);
  });

  test('历史超范围账目可编辑，但不能改到另一个自然年', () async {
    final id = await bookId();
    // 模拟历史超范围账目
    await db.into(db.accountItemTable).insert(AccountItemTable.toCreateCompanion(
          'u1',
          id,
          amount: -99,
          type: AccountItemType.expense,
          accountDate: '2024-05-01 10:00:00',
        ));
    final item = await db.select(db.accountItemTable).getSingle();

    // 保持原日期、改金额：允许
    final ok = await driver.updateItem('u1', id, item.id, amount: -100);
    expect(ok.ok, isTrue);

    // 改到年度内：允许
    final toYear = await driver.updateItem('u1', id, item.id,
        accountDate: '2026-05-01 10:00:00');
    expect(toYear.ok, isTrue);

    // 改到另一个超范围年份：拒绝
    final toOtherYear = await driver.updateItem('u1', id, item.id,
        accountDate: '2023-05-01 10:00:00');
    expect(toOtherYear.ok, isFalse);
  });
}
