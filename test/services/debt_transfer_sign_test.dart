import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/drivers/special/log.data_driver.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
import 'package:clsswjz_gui/enums/business_type.dart';
import 'package:clsswjz_gui/enums/debt_type.dart';
import 'package:clsswjz_gui/enums/operate_type.dart';
import 'package:clsswjz_gui/generated/l10n/app_localizations_zh.dart';
import 'package:clsswjz_gui/manager/database_manager.dart';
import 'package:clsswjz_gui/manager/l10n_manager.dart';
import 'package:clsswjz_gui/manager/service_manager.dart';
import 'package:clsswjz_gui/services/account_book_service.dart';
import 'package:clsswjz_gui/services/debt_data_repair_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late String bookId;
  final driver = LogDataDriver();

  setUpAll(() {
    L10nManager.init(AppLocalizationsZh());
  });

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    DatabaseManager.setDbForTest(db);
    await ServiceManager.init();
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: 'book',
          currencySymbol: '¥',
        ));
    bookId = (await db.select(db.accountBookTable).getSingle()).id;
  });

  tearDown(() async {
    await db.close();
  });

  test('创建借出债务账目金额为负，借入为正', () async {
    final lend = await driver.createDebt('u1', bookId,
        debtor: '张三',
        debtType: DebtType.lend,
        amount: 100,
        fundId: 'f1',
        debtDate: '2026-06-01');
    expect(lend.ok, isTrue);

    final borrow = await driver.createDebt('u1', bookId,
        debtor: '李四',
        debtType: DebtType.borrow,
        amount: 200,
        fundId: 'f1',
        debtDate: '2026-06-02');
    expect(borrow.ok, isTrue);

    final items = await db.select(db.accountItemTable).get();
    final lendItem = items.firstWhere((e) => e.categoryCode == 'LEND');
    final borrowItem = items.firstWhere((e) => e.categoryCode == 'BORROW');
    expect(lendItem.amount, -100);
    expect(lendItem.type, AccountItemType.transfer.code);
    expect(borrowItem.amount, 200);
  });

  test('借出并收款后转账类合计为 0，不影响实时现金净值', () async {
    final lend = await driver.createDebt('u1', bookId,
        debtor: '张三',
        debtType: DebtType.lend,
        amount: 100,
        fundId: 'f1',
        debtDate: '2026-06-01');
    final debtId = lend.data!;

    // 收款（COLLECTION，正数）
    final collect = await driver.createItem('u1', bookId,
        amount: 100,
        type: AccountItemType.transfer,
        accountDate: '2026-06-10 10:00:00',
        categoryCode: DebtType.lend.operationCategory,
        source: BusinessType.debt.code,
        sourceId: debtId);
    expect(collect.ok, isTrue);

    expect(await AccountBookService().getCurrentCashBalance(bookId), 0);
  });

  test('借出债务剩余金额计算不受符号修正影响', () async {
    final lend = await driver.createDebt('u1', bookId,
        debtor: '张三',
        debtType: DebtType.lend,
        amount: 100,
        fundId: 'f1',
        debtDate: '2026-06-01');
    final debtId = lend.data!;

    var debts = (await driver.listDebtsByBook('u1', bookId)).data!;
    expect(debts.single.totalAmount, 100);
    expect(debts.single.remainAmount, 100);

    // 收款 40（COLLECTION 正数）
    await driver.createItem('u1', bookId,
        amount: 40,
        type: AccountItemType.transfer,
        accountDate: '2026-06-10 10:00:00',
        categoryCode: DebtType.lend.operationCategory,
        source: BusinessType.debt.code,
        sourceId: debtId);
    debts = (await driver.listDebtsByBook('u1', bookId)).data!;
    expect(debts.single.remainAmount, 60);

    // 再收款 60 → 结清
    await driver.createItem('u1', bookId,
        amount: 60,
        type: AccountItemType.transfer,
        accountDate: '2026-06-11 10:00:00',
        categoryCode: DebtType.lend.operationCategory,
        source: BusinessType.debt.code,
        sourceId: debtId);
    debts = (await driver.listDebtsByBook('u1', bookId)).data!;
    expect(debts.single.remainAmount, 0);
  });

  test('历史正数借出账目会被修复为负数，且幂等', () async {
    final companion = AccountItemTable.toCreateCompanion(
      'u1',
      bookId,
      amount: 100,
      type: AccountItemType.transfer,
      accountDate: '2026-06-01 00:00:00',
      categoryCode: 'LEND',
      source: BusinessType.debt.code,
      sourceId: 'debt-old',
    );
    await db.into(db.accountItemTable).insert(companion);
    final id = companion.id.value;

    final fixed = await DebtDataRepairService.repairLendDebtTransferSigns('u1');
    expect(fixed, 1);

    final item = await (db.select(db.accountItemTable)
          ..where((t) => t.id.equals(id)))
        .getSingle();
    expect(item.amount, -100);

    // 已生成同步更新日志
    final logs = await (db.select(db.logSyncTable)
          ..where((t) => t.businessId.equals(id)))
        .get();
    expect(logs.any((l) => l.operateType == OperateType.update.code), isTrue);

    // 再次执行不再重复修复
    expect(await DebtDataRepairService.repairLendDebtTransferSigns('u1'), 0);
  });

  test('年度账本中债务类账目允许跨年，普通收支仍受年度限制', () async {
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: '2026年度账本',
          currencySymbol: '¥',
          bookType: 'YEARLY',
          yearlyYear: 2026,
        ));
    final yearlyBook = await (db.select(db.accountBookTable)
          ..where((t) => t.name.equals('2026年度账本')))
        .getSingle();
    final yearlyBookId = yearlyBook.id;

    // 债务创建：2025 年借入（账本年度外）允许
    final borrow = await driver.createDebt('u1', yearlyBookId,
        debtor: '李四',
        debtType: DebtType.borrow,
        amount: 100,
        fundId: 'f1',
        debtDate: '2025-12-01');
    expect(borrow.ok, isTrue);

    // 跨年还款：2026 年 1 月登记（在账本年度内）允许
    final repay = await driver.createItem('u1', yearlyBookId,
        amount: -100,
        type: AccountItemType.transfer,
        accountDate: '2026-01-10 10:00:00',
        categoryCode: DebtType.borrow.operationCategory,
        source: BusinessType.debt.code,
        sourceId: borrow.data!);
    expect(repay.ok, isTrue);

    // 2027 年债务还款（年度外）同样允许（债务不受年度限制）
    final repayNextYear = await driver.createItem('u1', yearlyBookId,
        amount: -50,
        type: AccountItemType.transfer,
        accountDate: '2027-02-01 10:00:00',
        categoryCode: DebtType.borrow.operationCategory,
        source: BusinessType.debt.code,
        sourceId: borrow.data!);
    expect(repayNextYear.ok, isTrue);

    // 普通支出 2027 年仍被年度限制拒绝
    final expense = await driver.createItem('u1', yearlyBookId,
        amount: -10,
        type: AccountItemType.expense,
        accountDate: '2027-01-01 10:00:00');
    expect(expense.ok, isFalse);
  });

  test('删除债务时级联删除关联转账账目', () async {
    final borrow = await driver.createDebt('u1', bookId,
        debtor: '李四',
        debtType: DebtType.borrow,
        amount: 100,
        fundId: 'f1',
        debtDate: '2026-06-01');
    final debtId = borrow.data!;
    await driver.createItem('u1', bookId,
        amount: -40,
        type: AccountItemType.transfer,
        accountDate: '2026-06-10 10:00:00',
        categoryCode: DebtType.borrow.operationCategory,
        source: BusinessType.debt.code,
        sourceId: debtId);

    expect((await driver.listDebtsByBook('u1', bookId)).data, hasLength(1));
    expect(
        await (db.select(db.accountItemTable)
              ..where((t) => t.sourceId.equals(debtId)))
            .get(),
        hasLength(2));

    final deleted = await driver.deleteDebt('u1', bookId, debtId);
    expect(deleted.ok, isTrue);
    expect((await driver.listDebtsByBook('u1', bookId)).data, isEmpty);
    expect(
        await (db.select(db.accountItemTable)
              ..where((t) => t.sourceId.equals(debtId)))
            .get(),
        isEmpty);
  });

  test('历史孤立债务转账账目会被清理，且幂等', () async {
    final companion = AccountItemTable.toCreateCompanion(
      'u1',
      bookId,
      amount: 100,
      type: AccountItemType.transfer,
      accountDate: '2026-06-01 00:00:00',
      categoryCode: 'BORROW',
      source: BusinessType.debt.code,
      sourceId: 'debt-deleted',
    );
    await db.into(db.accountItemTable).insert(companion);
    final id = companion.id.value;

    final deleted =
        await DebtDataRepairService.deleteOrphanDebtTransferItems('u1');
    expect(deleted, 1);
    final remaining = await (db.select(db.accountItemTable)
          ..where((t) => t.id.equals(id)))
        .get();
    expect(remaining, isEmpty);

    expect(await DebtDataRepairService.deleteOrphanDebtTransferItems('u1'), 0);
  });
}
