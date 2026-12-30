import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/drivers/special/log/builder/book.builder.dart';
import 'package:clsswjz_gui/enums/operate_type.dart';
import 'package:clsswjz_gui/enums/sync_state.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

LogSync _makeLog(String operateType, String operateData) {
  return LogSync(
    id: 'log',
    parentType: 'book',
    parentId: 'book-1',
    operatorId: 'u1',
    operatedAt: 1000,
    businessType: 'book',
    operateType: operateType,
    businessId: 'book-1',
    operateData: operateData,
    syncState: SyncState.unsynced.value,
    syncTime: -1,
  );
}

void main() {
  test('create 日志携带年度字段，fromCreateLog 还原', () {
    final json = AccountBookTable.toJsonString(
      AccountBookTable.toCreateCompanion(
        'u1',
        name: '2026',
        currencySymbol: '¥',
        bookType: 'YEARLY',
        yearlyYear: 2026,
        openingCashBalance: 100,
        closingCashBalance: 200,
      ),
    );
    final builder =
        BookCULog.fromCreateLog(_makeLog(OperateType.create.code, json));
    final data = builder.data!;
    expect(data.bookType.value, 'YEARLY');
    expect(data.yearlyYear.value, 2026);
    expect(data.openingCashBalance.value, 100);
    expect(data.closingCashBalance.value, 200);
  });

  test('历史 create 日志缺少新字段时不报错', () {
    const oldJson =
        '{"id":"book-1","name":"旧账本","currencySymbol":"¥","createdBy":"u1","updatedBy":"u1","createdAt":1000,"updatedAt":1000}';
    final builder =
        BookCULog.fromCreateLog(_makeLog(OperateType.create.code, oldJson));
    expect(builder.data, isNotNull);
    expect(builder.data!.bookType.present, isFalse);
  });

  test('update 日志：null 表示清空，缺键表示不改', () {
    final clearJson = AccountBookTable.toJsonString(
      AccountBookTable.toUpdateCompanion('u1',
          openingCashBalance: const Value(null)),
    );
    final builder =
        BookCULog.fromUpdateLog(_makeLog(OperateType.update.code, clearJson));
    expect(builder.data!.openingCashBalance.present, isTrue);
    expect(builder.data!.openingCashBalance.value, isNull);

    final onlyNameJson = AccountBookTable.toJsonString(
      AccountBookTable.toUpdateCompanion('u1', name: '新名字'),
    );
    final builder2 =
        BookCULog.fromUpdateLog(_makeLog(OperateType.update.code, onlyNameJson));
    expect(builder2.data!.openingCashBalance.present, isFalse);
    expect(builder2.data!.bookType.present, isFalse);
  });
}
