import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/drivers/special/log/builder/book_item.builder.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
import 'package:clsswjz_gui/enums/operate_type.dart';
import 'package:clsswjz_gui/enums/sync_state.dart';
import 'package:flutter_test/flutter_test.dart';

LogSync _makeLog(String operateType, String operateData) {
  return LogSync(
    id: 'log',
    parentType: 'book',
    parentId: 'book-1',
    operatorId: 'u1',
    operatedAt: 1000,
    businessType: 'item',
    operateType: operateType,
    businessId: 'item-1',
    operateData: operateData,
    syncState: SyncState.unsynced.value,
    syncTime: -1,
  );
}

void main() {
  test('create 日志携带 excludeFromStats 并可还原', () {
    final json = AccountItemTable.toJsonString(
      AccountItemTable.toCreateCompanion(
        'u1',
        'book-1',
        amount: -10,
        type: AccountItemType.expense,
        accountDate: '2026-05-01 10:00:00',
        excludeFromStats: true,
      ),
    );
    expect(json.contains('"excludeFromStats":true'), isTrue);
    final builder =
        ItemCULog.fromCreateLog(_makeLog(OperateType.create.code, json));
    expect(builder.data!.excludeFromStats.value, isTrue);
  });

  test('历史 create 日志缺少 excludeFromStats 默认 false', () {
    const oldJson =
        '{"id":"item-1","accountBookId":"book-1","amount":-10,"type":"EXPENSE","accountDate":"2026-05-01 10:00:00","createdBy":"u1","updatedBy":"u1","createdAt":1000,"updatedAt":1000}';
    final builder =
        ItemCULog.fromCreateLog(_makeLog(OperateType.create.code, oldJson));
    expect(builder.data, isNotNull);
    expect(builder.data!.excludeFromStats.value, isFalse);
  });

  test('update 日志携带 excludeFromStats', () {
    final json = AccountItemTable.toJsonString(
      AccountItemTable.toUpdateCompanion('u1', excludeFromStats: true),
    );
    final builder =
        ItemCULog.fromUpdateLog(_makeLog(OperateType.update.code, json));
    expect(builder.data!.excludeFromStats.present, isTrue);
    expect(builder.data!.excludeFromStats.value, isTrue);
  });

  test('历史 update 日志缺少 excludeFromStats 时不修改该字段', () {
    const oldJson = '{"amount":-20.0}';
    final builder =
        ItemCULog.fromUpdateLog(_makeLog(OperateType.update.code, oldJson));
    expect(builder.data!.excludeFromStats.present, isFalse);
  });
}
