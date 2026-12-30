import 'package:drift/drift.dart' hide Column;
import '../drivers/special/log/builder/book_item.builder.dart';
import '../drivers/special/log/builder/builder.dart';
import '../enums/account_type.dart';
import '../enums/business_type.dart';
import '../enums/debt_type.dart';
import '../manager/database_manager.dart';

/// 历史数据一次性修复
class DebtDataRepairService {
  DebtDataRepairService._();

  /// 修复历史版本「借出」债务账目符号错误：
  /// 旧版本创建借出债务时将原始 transfer 账目写成了正数（应为负数），
  /// 导致借出款项与收款方向相反、无法冲抵。
  /// 此处将 `type=TRANSFER & source=debt & categoryCode=LEND & amount>0`
  /// 的账目翻转成负数，并通过 ItemCULog 生成同步日志。
  /// 幂等：已为负数的账目不会再被处理。
  static Future<int> repairLendDebtTransferSigns(String userId) async {
    try {
      final db = DatabaseManager.db;
      final rows = await (db.select(db.accountItemTable)
            ..where((t) =>
                t.type.equals(AccountItemType.transfer.code) &
                t.source.equals(BusinessType.debt.code) &
                t.categoryCode.equals(DebtType.lend.code) &
                t.amount.isBiggerThanValue(0.0)))
          .get();
      var fixed = 0;
      for (final item in rows) {
        await ItemCULog.update(
          userId,
          item.accountBookId,
          item.id,
          amount: -item.amount.abs(),
        ).execute();
        fixed++;
      }
      return fixed;
    } catch (_) {
      // 修复失败不影响启动
      return 0;
    }
  }

  /// 清理历史版本删除债务时未级联删除的孤立转账账目：
  /// 找出 `source=debt` 但对应债务记录已不存在的账目，逐条删除并生成同步日志。
  /// 幂等：删除后再次执行不会重复处理。
  static Future<int> deleteOrphanDebtTransferItems(String userId) async {
    try {
      final db = DatabaseManager.db;
      final debtItems = await (db.select(db.accountItemTable)
            ..where((t) => t.source.equals(BusinessType.debt.code)))
          .get();
      if (debtItems.isEmpty) return 0;
      final debtIds = (await db.select(db.accountDebtTable).get())
          .map((e) => e.id)
          .toSet();
      var deleted = 0;
      for (final item in debtItems) {
        final sourceId = item.sourceId;
        if (sourceId != null && debtIds.contains(sourceId)) continue;
        await DeleteLog.buildBookSub(
                userId, item.accountBookId, BusinessType.item, item.id)
            .execute();
        deleted++;
      }
      return deleted;
    } catch (_) {
      // 修复失败不影响启动
      return 0;
    }
  }
}
