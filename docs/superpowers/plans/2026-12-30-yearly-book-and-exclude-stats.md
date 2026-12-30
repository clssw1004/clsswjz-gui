# 年度账本与账目「不计入收支」实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 为账本增加「普通账本 / 年度账本」类型（年度账本绑定自然年度、限制账目日期、记录起止现金净值并展示实时现金净值），并为账目增加「不计入收支」布尔标识，使其不参与任何收支统计与实时现金净值。

**Architecture:** 沿用项目现有分层：Drift 表 → DAO → LogBuilder（本地写入 + 同步日志）→ DataDriver → Provider → UI。账本新字段落在 `account_book_table`，账目新字段落在 `account_item_table`；类型/年份锁定规则集中在 `AccountBookService` 静态 helper，日期校验集中在新增的 `BookDateGuard`，统计排除统一在 SQL 查询加 `exclude_from_stats = false` 条件。

**Tech Stack:** Flutter、Provider、Drift (SQLite) + build_runner、intl、flutter_localizations (arb)。

**Spec:** `docs/superpowers/specs/2026-12-30-yearly-book-and-exclude-stats-design.md`

## Global Constraints

- 所有新功能必须在 `feat/` 分支开发，`main` 分支只用于文档/发版；开工前执行 `git checkout -b feat/yearly-book`（若已在该分支则跳过）。
- 界面显示文字必须走 `L10nManager.l10n.xxx`，不得硬编码中文；新增 key 同步写入 `lib/l10n/app_zh.arb`、`app_en.arb`、`app_zh_Hant.arb` 后执行 `flutter gen-l10n`。
- 不得使用过时 API（如 `withOpacity`，使用 `withValues(alpha: ...)` / `withAlpha(...)`）。
- 修改 Drift 表后必须执行 `dart run build_runner build --delete-conflicting-outputs` 重新生成 `lib/database/database.g.dart`。
- 提交信息使用 `feat:` / `test:` / `refactor:` 前缀，每个 Task 结束提交一次。
- 账本字段命名：`bookType`（`NORMAL`/`YEARLY`，null=历史未设置）、`yearlyYear`、`openingCashBalance`、`closingCashBalance`；计算值 `currentCashBalance`。
- 账目字段命名：`excludeFromStats`（bool，默认 false）。
- 所有 UI 修改前先查 `lib/widgets/common/` 是否有可复用组件，并遵循 `docs/design/ui_design.md`。
- 不得破坏既有测试：`test/database/book_dao_is_removed_test.dart` 中 `expect(db.schemaVersion, 21)` 需同步改为 22。

---

### Task 1: 数据表结构、枚举与迁移（schema 22）

**Files:**
- Create: `lib/enums/book_type.dart`
- Modify: `lib/database/tables/account_book_table.dart`
- Modify: `lib/database/tables/account_item_table.dart`
- Modify: `lib/database/database.dart:63`（schemaVersion）与 `:70-198`（onUpgrade）
- Modify: `test/database/book_dao_is_removed_test.dart`（schemaVersion 断言 21 → 22）
- Test: `test/database/yearly_book_schema_test.dart`
- Regenerate: `lib/database/database.g.dart`

**Interfaces:**
- Produces:
  - `enum BookType { normal('NORMAL'), yearly('YEARLY') }`，含 `final String code` 与 `static BookType? fromCode(String? code)`（未知/null 返回 null）。
  - `AccountBookTable` 新增列：`bookType`（`TextColumn?`）、`yearlyYear`（`IntColumn?`）、`openingCashBalance`（`RealColumn?`）、`closingCashBalance`（`RealColumn?`）。
  - `AccountBookTable.toCreateCompanion(String who, {required String name, String? description, required String currencySymbol, String? icon, String? defaultFundId, String? bookType, int? yearlyYear, double? openingCashBalance, double? closingCashBalance})`
  - `AccountBookTable.toUpdateCompanion(String who, {String? name, String? description, String? currencySymbol, String? icon, String? defaultFundId, Value<String?> bookType = const Value.absent(), Value<int?> yearlyYear = const Value.absent(), Value<double?> openingCashBalance = const Value.absent(), Value<double?> closingCashBalance = const Value.absent()})`
  - `AccountBookTable.toJsonString`：新字段在 `Value.present` 时写入（**允许 null**，`Value(null)` 序列化为 `"key": null`，用于同步清空）。
  - `AccountItemTable` 新增列 `excludeFromStats`（`BoolColumn`，default false）；`toCreateCompanion` 新增 `bool excludeFromStats = false`；`toUpdateCompanion` 新增 `bool? excludeFromStats`（用 `Value.absentIfNull(excludeFromStats)`）；`toJsonString` 新增 `excludeFromStats`。

- [ ] **Step 1: 创建分支**

```bash
git checkout main && git checkout -b feat/yearly-book
```

- [ ] **Step 2: 写失败测试 `test/database/yearly_book_schema_test.dart`**

```dart
import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/enums/book_type.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('BookType.fromCode 区分未设置与未知', () {
    expect(BookType.fromCode(null), isNull);
    expect(BookType.fromCode('NORMAL'), BookType.normal);
    expect(BookType.fromCode('YEARLY'), BookType.yearly);
    expect(BookType.fromCode('UNKNOWN'), isNull);
  });

  test('schemaVersion is 22 and book/yearly columns persist', () async {
    expect(db.schemaVersion, 22);

    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: '2026 年度账本',
          currencySymbol: '¥',
          bookType: BookType.yearly.code,
          yearlyYear: 2026,
          openingCashBalance: 1000.5,
          closingCashBalance: -20,
        ));

    final book = await (db.select(db.accountBookTable)
          ..where((t) => t.name.equals('2026 年度账本')))
        .getSingle();
    expect(book.bookType, 'YEARLY');
    expect(book.yearlyYear, 2026);
    expect(book.openingCashBalance, 1000.5);
    expect(book.closingCashBalance, -20);
  });

  test('update companion supports Value(null) to clear nullable fields', () async {
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: 'book',
          currencySymbol: '¥',
          openingCashBalance: 100,
        ));

    final book = await db.select(db.accountBookTable).getSingle();
    await (db.update(db.accountBookTable)..where((t) => t.id.equals(book.id)))
        .write(AccountBookTable.toUpdateCompanion('u1', openingCashBalance: const Value(null)));

    final updated = await db.select(db.accountBookTable).getSingle();
    expect(updated.openingCashBalance, isNull);
  });

  test('toJsonString writes nullable new fields when present, skips when absent', () {
    final createJson = AccountBookTable.toJsonString(
      AccountBookTable.toCreateCompanion('u1',
          name: 'b', currencySymbol: '¥', bookType: 'NORMAL'),
    );
    expect(createJson.contains('"bookType":"NORMAL"'), isTrue);
    expect(createJson.contains('openingCashBalance'), isFalse);

    final clearJson = AccountBookTable.toJsonString(
      AccountBookTable.toUpdateCompanion('u1', openingCashBalance: const Value(null)),
    );
    expect(clearJson.contains('"openingCashBalance":null'), isTrue);
  });

  test('excludeFromStats defaults to false and can be set to true', () async {
    final defaultItem = AccountItemTable.toCreateCompanion(
      'u1',
      'book-1',
      amount: -10,
      type: AccountItemType.expense,
      accountDate: '2026-05-01 10:00:00',
    );
    final defaultJson = AccountItemTable.toJsonString(defaultItem);
    expect(defaultJson.contains('"excludeFromStats":false'), isTrue);

    final excluded = AccountItemTable.toCreateCompanion(
      'u1',
      'book-1',
      amount: -20,
      type: AccountItemType.expense,
      accountDate: '2026-05-02 10:00:00',
      excludeFromStats: true,
    );
    expect(AccountItemTable.toJsonString(excluded).contains('"excludeFromStats":true'), isTrue);
  });
}
```

注：测试里需要 `import 'package:clsswjz_gui/enums/account_type.dart';`（`AccountItemType`）。

- [ ] **Step 3: 运行测试确认失败**

Run: `flutter test test/database/yearly_book_schema_test.dart`
Expected: 编译失败（`BookType`、字段、`excludeFromStats` 参数不存在）。

- [ ] **Step 4: 创建 `lib/enums/book_type.dart`**

```dart
/// 账本类型
enum BookType {
  /// 普通账本
  normal('NORMAL'),

  /// 年度账本
  yearly('YEARLY');

  final String code;
  const BookType(this.code);

  /// null 表示历史账本未设置；未知值同样返回 null
  static BookType? fromCode(String? code) {
    if (code == null) return null;
    for (final type in BookType.values) {
      if (type.code == code) return type;
    }
    return null;
  }
}
```

- [ ] **Step 5: 修改 `lib/database/tables/account_book_table.dart`**

在 `isRemoved` 之后新增列：

```dart
  /// 账本类型：NORMAL / YEARLY；null 表示历史账本尚未设置（仅可设置一次）
  TextColumn get bookType => text().nullable().named('book_type')();

  /// 年度账本的自然年度（如 2026），仅 YEARLY 使用
  IntColumn get yearlyYear => integer().nullable().named('yearly_year')();

  /// 起始现金净值，仅 YEARLY 使用（可为负）
  RealColumn get openingCashBalance =>
      real().nullable().named('opening_cash_balance')();

  /// 结束现金净值，仅 YEARLY 使用（可为负）
  RealColumn get closingCashBalance =>
      real().nullable().named('closing_cash_balance')();
```

`toUpdateCompanion` 改为：

```dart
  static AccountBookTableCompanion toUpdateCompanion(
    String who, {
    String? name,
    String? description,
    String? currencySymbol,
    String? icon,
    String? defaultFundId,
    Value<String?> bookType = const Value.absent(),
    Value<int?> yearlyYear = const Value.absent(),
    Value<double?> openingCashBalance = const Value.absent(),
    Value<double?> closingCashBalance = const Value.absent(),
  }) {
    return AccountBookTableCompanion(
      updatedBy: Value(who),
      updatedAt: Value(DateUtil.now()),
      name: Value.absentIfNull(name),
      description: Value.absentIfNull(description),
      icon: Value.absentIfNull(icon),
      defaultFundId: Value.absentIfNull(defaultFundId),
      currencySymbol: Value.absentIfNull(currencySymbol),
      bookType: bookType,
      yearlyYear: yearlyYear,
      openingCashBalance: openingCashBalance,
      closingCashBalance: closingCashBalance,
      createdBy: const Value.absent(),
      createdAt: const Value.absent(),
    );
  }
```

`toCreateCompanion` 新增参数并在 Companion 中设置：

```dart
  static AccountBookTableCompanion toCreateCompanion(String who,
          {required String name,
          String? description,
          required String currencySymbol,
          String? icon,
          String? defaultFundId,
          String? bookType,
          int? yearlyYear,
          double? openingCashBalance,
          double? closingCashBalance}) =>
      AccountBookTableCompanion(
        id: Value(IdUtil.genId()),
        name: Value(name),
        description: Value.absentIfNull(description),
        currencySymbol: Value(currencySymbol),
        icon: Value.absentIfNull(icon),
        defaultFundId: Value.absentIfNull(defaultFundId),
        bookType: Value.absentIfNull(bookType),
        yearlyYear: Value.absentIfNull(yearlyYear),
        openingCashBalance: Value.absentIfNull(openingCashBalance),
        closingCashBalance: Value.absentIfNull(closingCashBalance),
        createdBy: Value(who),
        createdAt: Value(DateUtil.now()),
        updatedBy: Value(who),
        updatedAt: Value(DateUtil.now()),
      );
```

`toJsonString` 追加（注意：用本地 helper 让 `Value(null)` 也序列化为 null，不能用 `MapUtil.setIfPresent`）：

```dart
    _setIfPresentAllowingNull(map, 'bookType', companion.bookType);
    _setIfPresentAllowingNull(map, 'yearlyYear', companion.yearlyYear);
    _setIfPresentAllowingNull(
        map, 'openingCashBalance', companion.openingCashBalance);
    _setIfPresentAllowingNull(
        map, 'closingCashBalance', companion.closingCashBalance);
```

并在类内新增私有静态方法：

```dart
  static void _setIfPresentAllowingNull(
      Map<String, dynamic> map, String key, Value<dynamic> value) {
    if (value.present) {
      map[key] = value.value;
    }
  }
```

- [ ] **Step 6: 修改 `lib/database/tables/account_item_table.dart`**

在 `sourceId` 之后新增列：

```dart
  /// 不计入收支标识：true 时不计入任何收支统计与实时现金净值
  BoolColumn get excludeFromStats =>
      boolean().named('exclude_from_stats').withDefault(const Constant(false))();
```

`toUpdateCompanion` 新增参数 `bool? excludeFromStats,` 并在 Companion 加 `excludeFromStats: Value.absentIfNull(excludeFromStats),`。
`toCreateCompanion` 新增参数 `bool excludeFromStats = false,` 并在 Companion 加 `excludeFromStats: Value(excludeFromStats),`。
`toJsonString` 追加 `MapUtil.setIfPresent(map, 'excludeFromStats', companion.excludeFromStats);`（bool 值 false 非 null，可正常写出）。

- [ ] **Step 7: 修改 `lib/database/database.dart`**

`schemaVersion` 改为 `22`；`onUpgrade` 在 `if (from < 21)` 之后追加：

```dart
          if (from < 22) {
            // 版本21到版本22的迁移：
            // account_book_table 新增账本类型/年度/起止现金净值
            // account_item_table 新增 exclude_from_stats
            try {
              await m.addColumn(accountBookTable, accountBookTable.bookType);
              await m.addColumn(accountBookTable, accountBookTable.yearlyYear);
              await m.addColumn(
                  accountBookTable, accountBookTable.openingCashBalance);
              await m.addColumn(
                  accountBookTable, accountBookTable.closingCashBalance);
              await m.addColumn(
                  accountItemTable, accountItemTable.excludeFromStats);
            } catch (_) {
              // 列已存在时忽略
            }
          }
```

- [ ] **Step 8: 更新既有测试断言**

`test/database/book_dao_is_removed_test.dart` 中 `expect(db.schemaVersion, 21);` 改为 `expect(db.schemaVersion, 22);`。

- [ ] **Step 9: 重新生成 Drift 代码**

Run: `dart run build_runner build --delete-conflicting-outputs`
Expected: 成功生成 `database.g.dart`（新增字段出现在 `AccountBook` / `AccountItem` 与 companion）。

- [ ] **Step 10: 运行测试确认通过**

Run: `flutter test test/database/yearly_book_schema_test.dart test/database/book_dao_is_removed_test.dart test/database/book_sync_fromlog_is_removed_test.dart`
Expected: 全部 PASS。

- [ ] **Step 11: 提交**

```bash
git add lib/enums/book_type.dart lib/database/tables/account_book_table.dart lib/database/tables/account_item_table.dart lib/database/database.dart lib/database/database.g.dart test/database/yearly_book_schema_test.dart test/database/book_dao_is_removed_test.dart
git commit -m "feat(db): 账本新增类型/年度/起止现金净值字段，账目新增不计入收支标识"
```

---

### Task 2: BookDateGuard 日期规则工具 + 单元测试

**Files:**
- Create: `lib/utils/book_date_guard.dart`
- Test: `test/utils/book_date_guard_test.dart`

**Interfaces:**
- Produces（全部为静态方法）：
  - `static int? bookYear(BookType? bookType, int? yearlyYear)` — 仅 YEARLY 且年份非 null 返回年份，否则 null（普通账本）。
  - `static bool isDateInBookYear(BookType? bookType, int? yearlyYear, String accountDate)`
  - `static bool canCreateDate(BookType? bookType, int? yearlyYear, String accountDate)`
  - `static bool canUpdateDate(BookType? bookType, int? yearlyYear, String newDate, String oldDate)`
  - `static DateTime? firstDate(BookType? bookType, int? yearlyYear)`
  - `static DateTime? lastDate(BookType? bookType, int? yearlyYear)`
  - `static DateTime clampDate(BookType? bookType, int? yearlyYear, DateTime date)`

- [ ] **Step 1: 写失败测试 `test/utils/book_date_guard_test.dart`**

```dart
import 'package:clsswjz_gui/enums/book_type.dart';
import 'package:clsswjz_gui/utils/book_date_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BookDateGuard', () {
    test('普通账本/未设置账本不限制日期', () {
      expect(BookDateGuard.isDateInBookYear(BookType.normal, null, '2020-01-01 00:00:00'), isTrue);
      expect(BookDateGuard.isDateInBookYear(null, null, '2020-01-01 00:00:00'), isTrue);
      expect(BookDateGuard.canCreateDate(BookType.normal, null, '1999-12-31 23:59:59'), isTrue);
      expect(BookDateGuard.firstDate(BookType.normal, null), isNull);
      expect(BookDateGuard.lastDate(null, null), isNull);
    });

    test('年度账本仅在年度内允许新增', () {
      expect(BookDateGuard.canCreateDate(BookType.yearly, 2026, '2026-01-01 00:00:00'), isTrue);
      expect(BookDateGuard.canCreateDate(BookType.yearly, 2026, '2026-12-31 23:59:59'), isTrue);
      expect(BookDateGuard.canCreateDate(BookType.yearly, 2026, '2025-12-31 23:59:59'), isFalse);
      expect(BookDateGuard.canCreateDate(BookType.yearly, 2026, '2027-01-01 00:00:00'), isFalse);
    });

    test('编辑：保留原日期或改到年度内允许；跨年改到其他自然年拒绝', () {
      // 同日期任意年份保持
      expect(BookDateGuard.canUpdateDate(BookType.yearly, 2026, '2024-05-01 10:00:00', '2024-05-01 10:00:00'), isTrue);
      // 年度内改日期允许
      expect(BookDateGuard.canUpdateDate(BookType.yearly, 2026, '2026-06-01 10:00:00', '2026-05-01 10:00:00'), isTrue);
      // 年度内改到年度外拒绝
      expect(BookDateGuard.canUpdateDate(BookType.yearly, 2026, '2027-01-01 10:00:00', '2026-05-01 10:00:00'), isFalse);
      // 历史超范围账目保持原年份允许（即使改了月日）
      expect(BookDateGuard.canUpdateDate(BookType.yearly, 2026, '2024-06-01 10:00:00', '2024-05-01 10:00:00'), isTrue);
      // 历史超范围账目改到另一个超范围年份拒绝
      expect(BookDateGuard.canUpdateDate(BookType.yearly, 2026, '2023-06-01 10:00:00', '2024-05-01 10:00:00'), isFalse);
    });

    test('日期选择器边界与默认日期收敛', () {
      expect(BookDateGuard.firstDate(BookType.yearly, 2026), DateTime(2026, 1, 1));
      expect(BookDateGuard.lastDate(BookType.yearly, 2026), DateTime(2026, 12, 31));
      expect(BookDateGuard.clampDate(BookType.yearly, 2026, DateTime(2025, 6, 1)), DateTime(2026, 1, 1));
      expect(BookDateGuard.clampDate(BookType.yearly, 2026, DateTime(2027, 6, 1)), DateTime(2026, 12, 31));
      expect(BookDateGuard.clampDate(BookType.yearly, 2026, DateTime(2026, 6, 1)), DateTime(2026, 6, 1));
      expect(BookDateGuard.clampDate(BookType.normal, null, DateTime(2027, 6, 1)), DateTime(2027, 6, 1));
    });
  });
}
```

- [ ] **Step 2: 运行测试确认失败**

Run: `flutter test test/utils/book_date_guard_test.dart`
Expected: 编译失败（文件不存在）。

- [ ] **Step 3: 实现 `lib/utils/book_date_guard.dart`**

```dart
import '../enums/book_type.dart';

/// 年度账本日期限制工具
class BookDateGuard {
  BookDateGuard._();

  /// 年度账本返回有效年份；普通账本/未设置账本返回 null
  static int? bookYear(BookType? bookType, int? yearlyYear) {
    if (bookType != BookType.yearly) return null;
    return yearlyYear;
  }

  /// 日期是否在年度账本允许范围内（普通账本恒为 true）
  static bool isDateInBookYear(
      BookType? bookType, int? yearlyYear, String accountDate) {
    final year = bookYear(bookType, yearlyYear);
    if (year == null) return true;
    if (accountDate.length < 4) return true;
    return accountDate.substring(0, 4) == year.toString().padLeft(4, '0');
  }

  /// 新增账目校验：年度账本内日期必须属于该自然年
  static bool canCreateDate(
      BookType? bookType, int? yearlyYear, String accountDate) {
    return isDateInBookYear(bookType, yearlyYear, accountDate);
  }

  /// 编辑账目校验：仅当日期被改到另一个自然年时拒绝；
  /// 保留原日期、改到年度内、或历史超范围账目保持原年份均允许
  static bool canUpdateDate(BookType? bookType, int? yearlyYear,
      String newDate, String oldDate) {
    if (newDate == oldDate) return true;
    if (isDateInBookYear(bookType, yearlyYear, newDate)) return true;
    if (newDate.length < 4 || oldDate.length < 4) return true;
    return newDate.substring(0, 4) == oldDate.substring(0, 4);
  }

  /// 日期选择器下界（普通账本返回 null）
  static DateTime? firstDate(BookType? bookType, int? yearlyYear) {
    final year = bookYear(bookType, yearlyYear);
    return year == null ? null : DateTime(year, 1, 1);
  }

  /// 日期选择器上界（普通账本返回 null）
  static DateTime? lastDate(BookType? bookType, int? yearlyYear) {
    final year = bookYear(bookType, yearlyYear);
    return year == null ? null : DateTime(year, 12, 31);
  }

  /// 将日期收敛到年度范围内（普通账本原样返回）
  static DateTime clampDate(
      BookType? bookType, int? yearlyYear, DateTime date) {
    final year = bookYear(bookType, yearlyYear);
    if (year == null) return date;
    if (date.year < year) return DateTime(year, 1, 1);
    if (date.year > year) return DateTime(year, 12, 31);
    return date;
  }
}
```

- [ ] **Step 4: 运行测试确认通过**

Run: `flutter test test/utils/book_date_guard_test.dart`
Expected: PASS。

- [ ] **Step 5: 提交**

```bash
git add lib/utils/book_date_guard.dart test/utils/book_date_guard_test.dart
git commit -m "feat: 新增年度账本日期限制工具 BookDateGuard"
```

---

### Task 3: 账本数据层（VO / Driver / LogBuilder / AccountBookService 规则与现金净值）

**Files:**
- Modify: `lib/models/vo/user_book_vo.dart`
- Modify: `lib/models/vo/book_meta.dart`
- Modify: `lib/drivers/data_driver.dart:73-95`
- Modify: `lib/drivers/special/log.data_driver.dart:162-244`
- Modify: `lib/drivers/special/log/builder/book.builder.dart`
- Modify: `lib/services/account_book_service.dart`
- Test: `test/database/book_sync_fromlog_fields_test.dart`
- Test: `test/services/account_book_service_test.dart`

**Interfaces:**
- Consumes: Task 1 的表字段、`BookType`、companion 新参数。
- Produces:
  - `UserBookVO` 新增字段：`BookType? bookType`、`int? yearlyYear`、`double? openingCashBalance`、`double? closingCashBalance`（构造可选参数；`fromAccountBook` 用 `BookType.fromCode(accountBook.bookType)`；`toAccountBook` 用 `bookType?.code`）。`BookMetaVO` 构造透传四个字段。
  - `BookDataDriver.createBook(..., String? bookType, int? yearlyYear, double? openingCashBalance, double? closingCashBalance)`
  - `BookDataDriver.updateBook(..., String? bookType, int? yearlyYear, double? openingCashBalance, double? closingCashBalance)`
  - `AccountBookService.canEditBookType(AccountBook book) => book.bookType == null`
  - `AccountBookService.canEditBookYear(AccountBook book) => book.bookType == null`
  - `static String? AccountBookService.validateBookTypeFields({required String? existingBookType, required int? existingYearlyYear, String? newBookType, int? newYearlyYear})` — 返回 null 表示允许，否则中文错误文案。
  - `Future<double> AccountBookService.getCurrentCashBalance(String bookId)` — 起始现金净值 + Σ(未排除账目金额)。

- [ ] **Step 1: 写失败测试 `test/services/account_book_service_test.dart`**

```dart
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
      return db.into(db.accountItemTable).insert(AccountItemTable.toCreateCompanion(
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
```

- [ ] **Step 2: 写失败测试 `test/database/book_sync_fromlog_fields_test.dart`**

```dart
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
    final builder = BookCULog.fromCreateLog(_makeLog(OperateType.create.code, json));
    final data = builder.data!;
    expect(data.bookType.value, 'YEARLY');
    expect(data.yearlyYear.value, 2026);
    expect(data.openingCashBalance.value, 100);
    expect(data.closingCashBalance.value, 200);
  });

  test('历史 create 日志缺少新字段时不报错', () {
    const oldJson = '{"id":"book-1","name":"旧账本","currencySymbol":"¥","createdBy":"u1","updatedBy":"u1","createdAt":1000,"updatedAt":1000}';
    final builder = BookCULog.fromCreateLog(_makeLog(OperateType.create.code, oldJson));
    expect(builder.data, isNotNull);
    expect(builder.data!.bookType.present, isFalse);
  });

  test('update 日志：null 表示清空，缺键表示不改', () {
    final clearJson = AccountBookTable.toJsonString(
      AccountBookTable.toUpdateCompanion('u1', openingCashBalance: const Value(null)),
    );
    final builder = BookCULog.fromUpdateLog(_makeLog(OperateType.update.code, clearJson));
    expect(builder.data!.openingCashBalance.present, isTrue);
    expect(builder.data!.openingCashBalance.value, isNull);

    final onlyNameJson = AccountBookTable.toJsonString(
      AccountBookTable.toUpdateCompanion('u1', name: '新名字'),
    );
    final builder2 = BookCULog.fromUpdateLog(_makeLog(OperateType.update.code, onlyNameJson));
    expect(builder2.data!.openingCashBalance.present, isFalse);
    expect(builder2.data!.bookType.present, isFalse);
  });
}
```

- [ ] **Step 3: 运行测试确认失败**

Run: `flutter test test/services/account_book_service_test.dart test/database/book_sync_fromlog_fields_test.dart`
Expected: 编译失败（`UserBookVO` 无字段、`validateBookTypeFields`/`getCurrentCashBalance` 不存在）。

- [ ] **Step 4: 修改 `lib/models/vo/user_book_vo.dart` 与 `lib/models/vo/book_meta.dart`**

`user_book_vo.dart`：
- `import '../../enums/book_type.dart';`
- 字段新增：

```dart
  /// 账本类型（null 表示历史未设置）
  final BookType? bookType;

  /// 年度账本的自然年度
  final int? yearlyYear;

  /// 起始现金净值（年度账本）
  final double? openingCashBalance;

  /// 结束现金净值（年度账本）
  final double? closingCashBalance;
```

构造函数加可选 `this.bookType, this.yearlyYear, this.openingCashBalance, this.closingCashBalance,`；
`fromAccountBook` 加：

```dart
      bookType: BookType.fromCode(accountBook.bookType),
      yearlyYear: accountBook.yearlyYear,
      openingCashBalance: accountBook.openingCashBalance,
      closingCashBalance: accountBook.closingCashBalance,
```

`toAccountBook` 加：

```dart
      bookType: bookType?.code,
      yearlyYear: yearlyYear,
      openingCashBalance: openingCashBalance,
      closingCashBalance: closingCashBalance,
```

`book_meta.dart` 构造函数 super(...) 中追加同样四项（`bookInfo.bookType` 等）。

- [ ] **Step 5: 修改 `AccountBookService`**

在 `account_book_service.dart` 中 `import '../enums/book_type.dart';`，新增：

```dart
  /// 是否允许设置/修改账本类型（集中锁定规则：仅历史未设置账本可设置一次）
  static bool canEditBookType(AccountBook book) => book.bookType == null;

  /// 是否允许设置/修改年度（集中锁定规则：仅历史未设置账本可设置一次）
  static bool canEditBookYear(AccountBook book) => book.bookType == null;

  /// 校验账本类型/年度字段
  /// 返回 null 表示允许；否则返回错误文案
  static String? validateBookTypeFields({
    required String? existingBookType,
    required int? existingYearlyYear,
    String? newBookType,
    int? newYearlyYear,
  }) {
    if (newBookType != null && BookType.fromCode(newBookType) == null) {
      return '无效的账本类型';
    }
    if (existingBookType != null &&
        newBookType != null &&
        newBookType != existingBookType) {
      return '账本类型设置后不可修改';
    }
    final effectiveType = existingBookType ?? newBookType ?? BookType.normal.code;
    final effectiveYear =
        existingBookType == null ? newYearlyYear : existingYearlyYear;

    if (effectiveType == BookType.yearly.code) {
      if (effectiveYear == null || effectiveYear < 1970 || effectiveYear > 2100) {
        return '年度账本必须选择有效的年份（1970-2100）';
      }
      if (existingBookType != null &&
          newYearlyYear != null &&
          newYearlyYear != existingYearlyYear) {
        return '账本年度的设置后不可修改';
      }
    }
    return null;
  }

  /// 年度账本实时现金净值 = 起始现金净值 + Σ(未标记「不计入收支」的账目金额)
  Future<double> getCurrentCashBalance(String bookId) async {
    final db = DatabaseManager.db;
    final book = await DaoManager.bookDao.findById(bookId);
    if (book == null) return 0;
    final opening = book.openingCashBalance ?? 0.0;
    final query = db.selectOnly(db.accountItemTable)
      ..addColumns([db.accountItemTable.amount.sum()])
      ..where(db.accountItemTable.accountBookId.equals(bookId) &
          db.accountItemTable.excludeFromStats.equals(false));
    final row = await query.getSingle();
    final sum = row.read(db.accountItemTable.amount.sum()) ?? 0.0;
    return opening + sum;
  }
```

- [ ] **Step 6: 修改 `lib/drivers/data_driver.dart` 的 `createBook` / `updateBook` 签名**

```dart
  Future<OperateResult<String>> createBook(String userId,
      {required String name,
      String? description,
      CurrencySymbol? currencySymbol,
      String? icon,
      String? defaultFundId,
      String? defaultFundName,
      String? defaultCategoryName,
      String? defaultShopName,
      String? bookType,
      int? yearlyYear,
      double? openingCashBalance,
      double? closingCashBalance,
      List<BookMemberVO> members = const []});
```

```dart
  Future<OperateResult<void>> updateBook(String userId, String bookId,
      {String? name,
      String? description,
      CurrencySymbol? currencySymbol,
      String? icon,
      String? defaultFundId,
      String? bookType,
      int? yearlyYear,
      double? openingCashBalance,
      double? closingCashBalance,
      List<BookMemberVO> members = const []});
```

- [ ] **Step 7: 修改 `book.builder.dart`**

- 顶部加 `import 'package:drift/drift.dart' show Value;`。
- `BookCULog.create` 新增参数 `String? bookType, int? yearlyYear, double? openingCashBalance, double? closingCashBalance`，传给 `AccountBookTable.toCreateCompanion`。
- `BookCULog.update` 新增参数：

```dart
      Value<String?> bookType = const Value.absent(),
      Value<int?> yearlyYear = const Value.absent(),
      Value<double?> openingCashBalance = const Value.absent(),
      Value<double?> closingCashBalance = const Value.absent(),
```

透传给 `AccountBookTable.toUpdateCompanion`。
- `BookCULog.fromUpdateLog`：

```dart
  static BookCULog fromUpdateLog(LogSync log) {
    Map<String, dynamic> data = jsonDecode(log.operateData);
    double? toDouble(dynamic v) => v == null ? null : (v as num).toDouble();
    return BookCULog.update(log.operatorId, log.parentId,
        name: data['name'],
        description: data['description'],
        currencySymbol: CurrencySymbol.fromSymbol(data['currencySymbol']),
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
```

- [ ] **Step 8: 修改 `LogDataDriver.createBook` / `updateBook`**

`createBook`：在调用 `BookCULog.create` 前校验：

```dart
    final createError = AccountBookService.validateBookTypeFields(
      existingBookType: null,
      existingYearlyYear: null,
      newBookType: bookType ?? BookType.normal.code,
      newYearlyYear: yearlyYear,
    );
    if (createError != null) {
      return OperateResult.failWithMessage(message: createError);
    }
    final effectiveType = bookType ?? BookType.normal.code;
    final isYearly = effectiveType == BookType.yearly.code;
```

调用 `BookCULog.create` 时传：

```dart
            bookType: effectiveType,
            yearlyYear: isYearly ? yearlyYear : null,
            openingCashBalance: isYearly ? openingCashBalance : null,
            closingCashBalance: isYearly ? closingCashBalance : null,
```

`updateBook`：开头：

```dart
    final existing = await DaoManager.bookDao.findById(bookId);
    if (existing == null) {
      return OperateResult.failWithMessage(message: '账本不存在');
    }
    final typeError = AccountBookService.validateBookTypeFields(
      existingBookType: existing.bookType,
      existingYearlyYear: existing.yearlyYear,
      newBookType: bookType,
      newYearlyYear: yearlyYear,
    );
    if (typeError != null) {
      return OperateResult.failWithMessage(message: typeError);
    }
    final canEditType = AccountBookService.canEditBookType(existing);
    final finalType = existing.bookType ?? bookType ?? BookType.normal.code;
    final isYearly = finalType == BookType.yearly.code;
    final finalYear = existing.yearlyYear ?? yearlyYear;

    final Value<String?> bookTypeValue =
        canEditType ? Value<String?>(finalType) : const Value.absent();
    final Value<int?> yearlyYearValue = isYearly
        ? (canEditType
            ? Value<int?>(finalYear)
            : const Value.absent())
        : const Value<int?>(null);
    final Value<double?> openingValue =
        isYearly ? Value<double?>(openingCashBalance) : const Value<double?>(null);
    final Value<double?> closingValue =
        isYearly ? Value<double?>(closingCashBalance) : const Value<double?>(null);
```

并传给 `BookCULog.update(... bookType: bookTypeValue, yearlyYear: yearlyYearValue, openingCashBalance: openingValue, closingCashBalance: closingValue)`。

注意：`AccountBookService` 是实例类，静态方法通过类名调用；需要确保 `log.data_driver.dart` 已 import `account_book_service.dart`（已有 `ServiceManager`，可按需 import）。

- [ ] **Step 9: 运行测试确认通过**

Run: `flutter test test/services/account_book_service_test.dart test/database/book_sync_fromlog_fields_test.dart`
Expected: PASS。

- [ ] **Step 10: 提交**

```bash
git add lib/models/vo/user_book_vo.dart lib/models/vo/book_meta.dart lib/services/account_book_service.dart lib/drivers/data_driver.dart lib/drivers/special/log.data_driver.dart lib/drivers/special/log/builder/book.builder.dart test/services/account_book_service_test.dart test/database/book_sync_fromlog_fields_test.dart
git commit -m "feat(book): 账本类型/年度/现金净值数据层与同步日志支持"
```

---

### Task 4: 账目 excludeFromStats 数据层（VO / Driver / LogBuilder / Provider）

**Files:**
- Modify: `lib/models/vo/user_item_vo.dart`
- Modify: `lib/drivers/data_driver.dart:104-138`
- Modify: `lib/drivers/special/log.data_driver.dart:260-366`
- Modify: `lib/drivers/special/log/builder/book_item.builder.dart`
- Modify: `lib/providers/item_form_provider.dart`
- Test: `test/database/item_sync_exclude_stats_test.dart`

**Interfaces:**
- Consumes: Task 1 的 `excludeFromStats` 列与 companion 参数。
- Produces:
  - `UserItemVO.excludeFromStats`（`bool`，默认 `false`；`fromAccountItem`/`toAccountItem`/`copyWith` 透传）。
  - `createItem(..., bool excludeFromStats = false)`；`updateItem(..., bool? excludeFromStats)`。
  - `ItemCULog.create(..., bool excludeFromStats = false)`；`ItemCULog.update(..., bool? excludeFromStats)`；`fromCreateLog` 对缺失键 `data['excludeFromStats'] ??= false`；`fromUpdateLog` 读取 `data['excludeFromStats'] as bool?`。
  - `ItemFormProvider.updateExcludeFromStats(bool)`、`updateExcludeFromStatsAndSave(bool)`；`partUpdate({..., bool? excludeFromStats})`；`create()` 传 `excludeFromStats: _item.excludeFromStats`。

- [ ] **Step 1: 写失败测试 `test/database/item_sync_exclude_stats_test.dart`**

```dart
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
    final builder = ItemCULog.fromCreateLog(_makeLog(OperateType.create.code, json));
    expect(builder.data!.excludeFromStats.value, isTrue);
  });

  test('历史 create 日志缺少 excludeFromStats 默认 false', () {
    const oldJson = '{"id":"item-1","accountBookId":"book-1","amount":-10,"type":"EXPENSE","accountDate":"2026-05-01 10:00:00","createdBy":"u1","updatedBy":"u1","createdAt":1000,"updatedAt":1000}';
    final builder = ItemCULog.fromCreateLog(_makeLog(OperateType.create.code, oldJson));
    expect(builder.data, isNotNull);
    expect(builder.data!.excludeFromStats.value, isFalse);
  });

  test('update 日志携带 excludeFromStats', () {
    final json = AccountItemTable.toJsonString(
      AccountItemTable.toUpdateCompanion('u1', excludeFromStats: true),
    );
    final builder = ItemCULog.fromUpdateLog(_makeLog(OperateType.update.code, json));
    expect(builder.data!.excludeFromStats.present, isTrue);
    expect(builder.data!.excludeFromStats.value, isTrue);
  });

  test('历史 update 日志缺少 excludeFromStats 时不修改该字段', () {
    const oldJson = '{"amount":-20}';
    final builder = ItemCULog.fromUpdateLog(_makeLog(OperateType.update.code, oldJson));
    expect(builder.data!.excludeFromStats.present, isFalse);
  });
}
```

- [ ] **Step 2: 运行测试确认失败**

Run: `flutter test test/database/item_sync_exclude_stats_test.dart`
Expected: 编译失败/断言失败（`excludeFromStats` 参数或字段不存在）。

- [ ] **Step 3: 修改 `UserItemVO`**

- 新增字段 `bool excludeFromStats;`（放在 `sourceId` 附近）。
- 构造函数加 `this.excludeFromStats = false,`。
- `fromAccountItem` 加 `excludeFromStats: item.excludeFromStats,`。
- `toAccountItem` 加 `excludeFromStats: vo.excludeFromStats,`。
- `copyWith` 加参数 `bool? excludeFromStats,` 并传 `excludeFromStats: excludeFromStats ?? this.excludeFromStats,`。

- [ ] **Step 4: 修改 Driver 接口与实现**

`data_driver.dart`：`createItem` 加 `bool excludeFromStats = false,`；`updateItem` 加 `bool? excludeFromStats,`。
`log.data_driver.dart`：`createItem` 透传 `excludeFromStats: excludeFromStats` 给 `ItemCULog.create`；`updateItem` 透传 `excludeFromStats: excludeFromStats` 给 `ItemCULog.update`。

- [ ] **Step 5: 修改 `book_item.builder.dart`**

- `ItemCULog.create` 新增 `bool excludeFromStats = false,` 传给 `AccountItemTable.toCreateCompanion(..., excludeFromStats: excludeFromStats)`。
- `ItemCULog.update` 新增 `bool? excludeFromStats,` 传给 `AccountItemTable.toUpdateCompanion(..., excludeFromStats: excludeFromStats)`。
- `fromCreateLog` 在 `AccountItem.fromJson(data)` 之前加 `data['excludeFromStats'] ??= false;`。
- `fromUpdateLog` 的 `ItemCULog.update(...)` 调用加 `excludeFromStats: data['excludeFromStats'] as bool?,`。
- `data2Json` 无需改（`toJsonString` 已包含字段）。

- [ ] **Step 6: 修改 `ItemFormProvider`**

- `create()` 中 `createItem(...)` 加 `excludeFromStats: _item.excludeFromStats,`。
- `partUpdate` 新增参数 `bool? excludeFromStats,` 并传给 `driver.updateItem(..., excludeFromStats: excludeFromStats)`。
- 新增方法：

```dart
  /// 更新不计入收支标识
  void updateExcludeFromStats(bool exclude) {
    _item = _item.copyWith(excludeFromStats: exclude);
    notifyListeners();
  }

  /// 更新不计入收支标识并保存（编辑模式）
  Future<void> updateExcludeFromStatsAndSave(bool exclude) async {
    updateExcludeFromStats(exclude);
    await partUpdate(excludeFromStats: exclude);
  }
```

- [ ] **Step 7: 运行测试确认通过**

Run: `flutter test test/database/item_sync_exclude_stats_test.dart`
Expected: PASS。

- [ ] **Step 8: 提交**

```bash
git add lib/models/vo/user_item_vo.dart lib/drivers/data_driver.dart lib/drivers/special/log.data_driver.dart lib/drivers/special/log/builder/book_item.builder.dart lib/providers/item_form_provider.dart test/database/item_sync_exclude_stats_test.dart
git commit -m "feat(item): 账目新增不计入收支标识的数据层与同步支持"
```

---

### Task 5: 驱动层日期校验 + 固定收支跳过 + 波荷导入放行

**Files:**
- Modify: `lib/drivers/special/log.data_driver.dart:260-366`
- Modify: `lib/services/recurring_config_service.dart:47-75`
- Modify: `lib/import/bohe/bohe_data.import.dart:122`
- Test: `test/services/log_driver_date_guard_test.dart`

**Interfaces:**
- Consumes: `BookDateGuard`（Task 2）、`UserBookVO` 字段（Task 3）。

- [ ] **Step 1: 写失败测试 `test/services/log_driver_date_guard_test.dart`**

```dart
import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/drivers/special/log.data_driver.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
import 'package:clsswjz_gui/enums/book_type.dart';
import 'package:clsswjz_gui/manager/database_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  final driver = LogDataDriver();

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    DatabaseManager.setDbForTest(db);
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
```

注：`AccountItemTable.toCreateCompanion` 需加可选 `String? id` 参数以便测试插入固定 ID（`id: id == null ? Value(IdUtil.genId()) : Value(id)`），并在上面的实现中一并修改。

- [ ] **Step 2: 运行测试确认失败**

Run: `flutter test test/services/log_driver_date_guard_test.dart`
Expected: 失败（未校验日期，`outside.ok` 为 true）。

- [ ] **Step 3: 修改 `AccountItemTable.toCreateCompanion` 支持可选 id**

签名加 `String? id,`，Companion 中 `id: Value(id ?? IdUtil.genId()),`。

- [ ] **Step 4: 修改 `LogDataDriver.createItem` 与 `updateItem`**

`createItem` 开头（在 `ItemCULog.create` 前）：

```dart
    final book = await DaoManager.bookDao.findById(bookId);
    if (book != null &&
        !BookDateGuard.canCreateDate(
            BookType.fromCode(book.bookType), book.yearlyYear, accountDate)) {
      return OperateResult.failWithMessage(
          message: '年度账本只能记录 ${book.yearlyYear} 年内的账目');
    }
```

`updateItem` 在 `ItemCULog.update` 前（仅当 `accountDate != null`）：

```dart
    if (accountDate != null) {
      final oldItem = await DaoManager.itemDao.findById(itemId);
      final book = await DaoManager.bookDao.findById(bookId);
      if (oldItem != null &&
          book != null &&
          !BookDateGuard.canUpdateDate(BookType.fromCode(book.bookType),
              book.yearlyYear, accountDate, oldItem.accountDate)) {
        return OperateResult.failWithMessage(
            message: '年度账本只能记录 ${book.yearlyYear} 年内的账目');
      }
    }
```

加 import `../../utils/book_date_guard.dart` 与 `../../enums/book_type.dart`。

- [ ] **Step 5: 修改 `recurring_config_service.dart`**

在生成目标日期后、`ItemCULog.create` 前加：

```dart
      // 年度账本：目标日期超出账本年度则跳过
      final book = await DaoManager.bookDao.findById(config.accountBookId);
      if (book != null &&
          !BookDateGuard.canCreateDate(BookType.fromCode(book.bookType),
              book.yearlyYear, '$targetDate 08:00:00')) {
        return 'skip';
      }
```

加 import `../utils/book_date_guard.dart` 与 `../enums/book_type.dart`。

- [ ] **Step 6: 修改波荷导入 `lib/import/bohe/bohe_data.import.dart:122`**

将 `await DriverFactory.driver.createItem(...)` 替换为 `ItemCULog.create(...).execute()`（导入允许任意日期，绕过年度校验）：

```dart
        await ItemCULog.create(
            userNickNameMap[record.author]?.id ?? who, bookMeta.id,
            amount: record.amount,
            type: AccountItemType.fromCode(record.type) ??
                AccountItemType.expense,
            description: record.description,
            accountDate: record.date.toString(),
            categoryCode: category?.code,
            fundId: fund?.id,
            shopCode: shop?.code,
            tagCodes: tag?.code != null ? [tag!.code] : null,
            projectCode: project?.code).execute();
```

加 import `../../drivers/special/log/builder/book_item.builder.dart`（按文件实际相对路径调整并移除未使用的 `DriverFactory` import 若不再使用）。

- [ ] **Step 7: 运行测试确认通过**

Run: `flutter test test/services/log_driver_date_guard_test.dart`
Expected: PASS。

- [ ] **Step 8: 提交**

```bash
git add lib/database/tables/account_item_table.dart lib/drivers/special/log.data_driver.dart lib/services/recurring_config_service.dart lib/import/bohe/bohe_data.import.dart test/services/log_driver_date_guard_test.dart
git commit -m "feat: 年度账本新增/编辑账目日期校验，固定收支跨年跳过，导入放行"
```

---

### Task 6: StatisticService 排除「不计入收支」账目

**Files:**
- Modify: `lib/services/statistic_service.dart`（含全部统计查询方法）
- Test: `test/services/statistic_service_exclude_test.dart`

**Interfaces:**
- Consumes: `accountItemTable.excludeFromStats`。

- [ ] **Step 1: 写失败测试 `test/services/statistic_service_exclude_test.dart`**

```dart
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

    Future<void> add(double amount, AccountItemType type,
        String date, {bool exclude = false, String? category}) {
      return db.into(db.accountItemTable).insert(AccountItemTable.toCreateCompanion(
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
    final monthDate = '${now.year}-${now.month.toString().padLeft(2, '0')}-10 10:00:00';
    final todayDate = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} 12:00:00';

    await add(-100, AccountItemType.expense, monthDate, category: 'C1');
    await add(300, AccountItemType.income, monthDate, category: 'C2');
    await add(-50, AccountItemType.expense, todayDate, category: 'C1');

    // 被排除的账目
    await add(-888, AccountItemType.expense, monthDate, exclude: true, category: 'C1');
    await add(999, AccountItemType.income, monthDate, exclude: true, category: 'C2');
    await add(-777, AccountItemType.expense, todayDate, exclude: true, category: 'C1');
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
    final expense = groups.firstWhere((g) => g.itemType == AccountItemType.expense);
    final income = groups.firstWhere((g) => g.itemType == AccountItemType.income);
    expect(expense.categoryGroupList.fold<double>(0, (s, c) => s + c.amount), -150);
    expect(income.categoryGroupList.fold<double>(0, (s, c) => s + c.amount), 300);
    expect(expense.categoryGroupList.firstWhere((c) => c.categoryCode == 'C1').count, 2);
  });

  test('getCurrentMonthDailyStatistic / User / Project 不计入被排除账目', () async {
    final daily = await service.getCurrentMonthDailyStatistic(bookId);
    final sum = daily.data!.fold<double>(0, (s, d) => s + d.income + d.expense);
    expect(sum, 150);

    final userMonthly = await service.getCurrentMonthUserStatistic(bookId);
    final u = userMonthly.data!.firstWhere((e) => e.userId == 'u1');
    expect(u.income, 300);
    expect(u.expense, -150);
    expect(u.count, 2);

    final projectMonthly = await service.getCurrentMonthProjectStatistic(bookId);
    expect(projectMonthly.data, isEmpty);
  });
}
```

注：`UserMonthlyStatisticVO.count` 的具体字段名以 `lib/models/vo/statistic_vo.dart` 为准；如字段名不同，按实际字段断言。

- [ ] **Step 2: 运行测试确认失败**

Run: `flutter test test/services/statistic_service_exclude_test.dart`
Expected: FAIL（被排除账目被计入，金额不符）。

- [ ] **Step 3: 修改 `lib/services/statistic_service.dart`**

在以下每个 `db.selectOnly(db.accountItemTable)` / `db.select(db.accountItemTable)` 的 `where(...)` 中追加 `& db.accountItemTable.excludeFromStats.equals(false)`：

1. `getLastDayStatistic`：`lastDayQuery`、`incomeQuery`、`refundQuery`、`expenseQuery`。
2. `getCurrentMonthStatistic`：`incomeQuery`、`refundQuery`、`expenseQuery`。
3. `getAllTimeStatistic`：`incomeQuery`、`refundQuery`、`expenseQuery`。
4. `statisticGroupByCategory`：`incomeQuery`、`expenseQuery`。
5. `getCurrentMonthDailyStatistic`：`dateQuery`、`incomeQuery`、`expenseQuery`、`refundQuery`。
6. `getCurrentMonthUserStatistic`：`incomeQuery`、`expenseQuery`。
7. `getCurrentMonthProjectStatistic`：`dateFilterIncome`、`dateFilterExpense`（两处条件表达式中追加 `& db.accountItemTable.excludeFromStats.equals(false)`）。

示例（`getAllTimeStatistic` 的 incomeQuery）：

```dart
    final incomeQuery = db.selectOnly(db.accountItemTable)
      ..where(db.accountItemTable.accountBookId.equals(accountBookId) &
          db.accountItemTable.excludeFromStats.equals(false) &
          db.accountItemTable.type.equals(AccountItemType.income.code) &
          ...);
```

其余方法同样处理；`refundSubQuery` 子查询保持原样（只过滤被统计行本身）。

- [ ] **Step 4: 运行测试确认通过**

Run: `flutter test test/services/statistic_service_exclude_test.dart`
Expected: PASS。

- [ ] **Step 5: 提交**

```bash
git add lib/services/statistic_service.dart test/services/statistic_service_exclude_test.dart
git commit -m "feat(statistic): 统计服务排除不计入收支的账目"
```

---

### Task 7: MonthlyReportService 排除「不计入收支」账目

**Files:**
- Modify: `lib/services/monthly_report_service.dart`
- Test: `test/services/monthly_report_exclude_test.dart`

**Interfaces:**
- Consumes: `accountItemTable.excludeFromStats`。

- [ ] **Step 1: 写失败测试 `test/services/monthly_report_exclude_test.dart`**

```dart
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
  final service = MonthlyReportService();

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
        {bool exclude = false}) {
      return db.into(db.accountItemTable).insert(AccountItemTable.toCreateCompanion(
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
    await add(-999, AccountItemType.expense, '2026-03-07 10:00:00', exclude: true);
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
```

注：`buildReport` 返回 `MonthlyReportVO`，收支使用 `report.summary.totalIncome` / `report.summary.totalExpense`（支出为负值），笔数为 `report.itemCount`，分类项为 `report.categoryExpenses`（`CategoryExpenseItem.count`）。

- [ ] **Step 2: 运行测试确认失败**

Run: `flutter test test/services/monthly_report_exclude_test.dart`
Expected: FAIL（金额/笔数包含被排除账目）。

- [ ] **Step 3: 修改 `lib/services/monthly_report_service.dart`**

在以下查询的 `where` 中追加 `& _db.accountItemTable.excludeFromStats.equals(false)`（对 lambda 形式 `t` 则 `& t.excludeFromStats.equals(false)`）：

1. `_querySum`：`..where(... & _db.accountItemTable.excludeFromStats.equals(false) & ...)`
2. `_queryCount`：lambda 中 `t.accountBookId.equals(bookId) & t.excludeFromStats.equals(false) & ...`
3. `_queryCategoryExpenses`
4. `_queryDailyStats`：`t.excludeFromStats.equals(false)`
5. `_queryExpenseItems`：`t.excludeFromStats.equals(false)`
6. `_queryMonthlyTrend`：查询每月汇总的 `where` 条件中加 `excludeFromStats.equals(false)`。

- [ ] **Step 4: 运行测试确认通过**

Run: `flutter test test/services/monthly_report_exclude_test.dart`
Expected: PASS。

- [ ] **Step 5: 提交**

```bash
git add lib/services/monthly_report_service.dart test/services/monthly_report_exclude_test.dart
git commit -m "feat(report): 月报统计排除不计入收支的账目"
```

---

### Task 8: 国际化文案（arb + gen-l10n）

**Files:**
- Modify: `lib/l10n/app_en.arb`（模板文件，key 必须存在于此处）
- Modify: `lib/l10n/app_zh.arb`
- Modify: `lib/l10n/app_zh_Hant.arb`
- Regenerate: `lib/generated/l10n/app_localizations*.dart`（`flutter gen-l10n`）

**Interfaces:**
- Produces（`L10nManager.l10n.xxx`）：
  - `bookType`、`normalBook`、`yearlyBook`、`bookYear`、`bookTypeLockedHint`
  - `openingCashBalance`、`closingCashBalance`、`currentCashBalance`
  - `excludeFromStats`
  - `dateOutsideBookYear`

- [ ] **Step 1: 在三个 arb 文件中追加 key（放到文件末尾最后一个 `}` 之前，注意逗号）**

`app_en.arb`：

```json
    "bookType": "Book Type",
    "normalBook": "Normal Book",
    "yearlyBook": "Yearly Book",
    "bookYear": "Year",
    "bookTypeLockedHint": "This setting cannot be changed after saving",
    "openingCashBalance": "Opening Cash Balance",
    "closingCashBalance": "Closing Cash Balance",
    "currentCashBalance": "Current Cash Balance",
    "excludeFromStats": "Exclude from Income & Expense",
    "dateOutsideBookYear": "This yearly book only accepts entries within its year"
```

`app_zh.arb`：

```json
    "bookType": "账本类型",
    "normalBook": "普通账本",
    "yearlyBook": "年度账本",
    "bookYear": "年度",
    "bookTypeLockedHint": "保存后不可修改",
    "openingCashBalance": "起始现金净值",
    "closingCashBalance": "结束现金净值",
    "currentCashBalance": "实时现金净值",
    "excludeFromStats": "不计入收支",
    "dateOutsideBookYear": "年度账本只能记录该年度内的账目"
```

`app_zh_Hant.arb`：

```json
    "bookType": "帳本類型",
    "normalBook": "普通帳本",
    "yearlyBook": "年度帳本",
    "bookYear": "年度",
    "bookTypeLockedHint": "儲存後不可修改",
    "openingCashBalance": "起始現金淨值",
    "closingCashBalance": "結束現金淨值",
    "currentCashBalance": "即時現金淨值",
    "excludeFromStats": "不計入收支",
    "dateOutsideBookYear": "年度帳本只能記錄該年度內的帳目"
```

- [ ] **Step 2: 生成代码**

Run: `flutter gen-l10n`
Expected: 无错误，`lib/generated/l10n/app_localizations.dart` 出现新 getter。

- [ ] **Step 3: 静态检查**

Run: `flutter analyze lib/generated/l10n`
Expected: 无 error。

- [ ] **Step 4: 提交**

```bash
git add lib/l10n lib/generated/l10n
git commit -m "feat(l10n): 新增年度账本与不计入收支文案"
```

---

### Task 9: 账本表单页（类型 / 年度 / 起止净值 / 实时净值）

**Files:**
- Modify: `lib/pages/book/book_form_page.dart`

**Interfaces:**
- Consumes: `BookType`、`UserBookVO` 新字段、`Driver.createBook/updateBook` 新参数（Task 3）、`AccountBookService.getCurrentCashBalance`、l10n（Task 8）。

- [ ] **Step 1: 在 `_BookFormPageState` 添加状态与解析方法**

```dart
  BookType _bookType = BookType.normal;
  final _yearController = TextEditingController();
  final _openingController = TextEditingController();
  final _closingController = TextEditingController();
  double? _currentCashBalance;

  bool get _canEditType => isCreateMode || widget.book!.bookType == null;

  double? _parseAmount(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }
```

`initState()` 中（`if (!isCreateMode)` 分支内补充）：

```dart
      _bookType = widget.book!.bookType ?? BookType.normal;
      _yearController.text =
          (widget.book!.yearlyYear ?? DateTime.now().year).toString();
      _openingController.text = widget.book!.openingCashBalance?.toString() ?? '';
      _closingController.text = widget.book!.closingCashBalance?.toString() ?? '';
```

`else` 分支（创建模式）：`_yearController.text = DateTime.now().year.toString();`
`initState()` 末尾调用 `_loadCashBalance();`；`dispose()` 释放三个新 controller；新增：

```dart
  Future<void> _loadCashBalance() async {
    if (isCreateMode || _bookType != BookType.yearly) return;
    final value = await ServiceManager.accountBookService
        .getCurrentCashBalance(widget.book!.id);
    if (mounted) setState(() => _currentCashBalance = value);
  }
```

（import `../../manager/service_manager.dart`、`../../enums/book_type.dart`。）

- [ ] **Step 2: 更新 `create()` 与 `update()`**

`create()`：

```dart
  Future<OperateResult<void>> create() async {
    final isYearly = _bookType == BookType.yearly;
    return await DriverFactory.driver.createBook(
      AppConfigManager.instance.userId,
      name: _nameController.text,
      description: _descriptionController.text,
      currencySymbol: _currencySymbol,
      icon: _icon,
      members: _members,
      defaultFundId: _defaultFundId,
      bookType: _bookType.code,
      yearlyYear: isYearly ? int.tryParse(_yearController.text.trim()) : null,
      openingCashBalance: isYearly ? _parseAmount(_openingController.text) : null,
      closingCashBalance: isYearly ? _parseAmount(_closingController.text) : null,
    );
  }
```

`update()`：

```dart
  Future<OperateResult<void>> update() async {
    final isYearly = _bookType == BookType.yearly;
    return await DriverFactory.driver.updateBook(
      AppConfigManager.instance.userId,
      widget.book!.id,
      name: _nameController.text,
      currencySymbol: _currencySymbol,
      icon: _icon,
      description: _descriptionController.text,
      members: _members,
      defaultFundId: _defaultFundId,
      bookType: _canEditType ? _bookType.code : null,
      yearlyYear: _canEditType && isYearly
          ? int.tryParse(_yearController.text.trim())
          : null,
      openingCashBalance: isYearly ? _parseAmount(_openingController.text) : null,
      closingCashBalance: isYearly ? _parseAmount(_closingController.text) : null,
    );
  }
```

- [ ] **Step 3: 新增 `_buildBookTypeSection`**

```dart
  Widget _buildBookTypeSection(ThemeData theme, ColorScheme colorScheme) {
    final l10n = L10nManager.l10n;
    final isYearly = _bookType == BookType.yearly;

    return CommonCardContainer(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.category_outlined, size: 18, color: colorScheme.primary),
              const SizedBox(width: 6),
              Text(l10n.bookType,
                  style: theme.textTheme.titleSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 12),
          if (_canEditType) ...[
            SizedBox(
              width: double.infinity,
              child: CommonSegmentedButton<BookType>(
                segments: [
                  ButtonSegment(
                      value: BookType.normal,
                      label: Text(l10n.normalBook),
                      icon: const Icon(Icons.book_outlined)),
                  ButtonSegment(
                      value: BookType.yearly,
                      label: Text(l10n.yearlyBook),
                      icon: const Icon(Icons.calendar_month_outlined)),
                ],
                selected: {_bookType},
                onSelectionChanged: (selected) {
                  setState(() => _bookType = selected.first);
                },
              ),
            ),
            if (!isCreateMode)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l10n.bookTypeLockedHint,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: colorScheme.onSurfaceVariant)),
              ),
          ] else
            Text(
              bookType == BookType.yearly
                  ? '${l10n.yearlyBook} ${widget.book!.yearlyYear ?? ''}'
                  : l10n.normalBook,
              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          if (isYearly) ...[
            const SizedBox(height: 16),
            if (_canEditType)
              TextFormField(
                controller: _yearController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.bookYear),
                validator: (value) {
                  final year = int.tryParse((value ?? '').trim());
                  if (year == null || year < 1970 || year > 2100) {
                    return l10n.bookYear;
                  }
                  return null;
                },
              ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _openingController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: InputDecoration(
                labelText: l10n.openingCashBalance,
                prefixIcon: const Icon(Icons.savings_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _closingController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: InputDecoration(
                labelText: l10n.closingCashBalance,
                prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
              ),
            ),
            if (!isCreateMode) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.trending_up_rounded, size: 18, color: colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(l10n.currentCashBalance,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant)),
                  const Spacer(),
                  Text(
                    _currentCashBalance == null
                        ? '--'
                        : '${_currencySymbol.symbol}${_currentCashBalance!.toStringAsFixed(2)}',
                    style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600, color: colorScheme.primary),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
```

注意上面 read-only 分支里的 `bookType == BookType.yearly` 应为 `_bookType == BookType.yearly`；imports 增加 `../../widgets/common/common_segmented_button.dart`。

- [ ] **Step 4: 在 `build` 的 ListView 中插入该区块**

在 `_buildAnimatedSection(0, _buildHeroSection(...))` 之后：

```dart
            SizedBox(height: spacing.formGroupSpacing),
            _buildBookTypeSection(theme, colorScheme),
```

- [ ] **Step 5: 编译检查**

Run: `flutter analyze lib/pages/book/book_form_page.dart`
Expected: 无 error（info/warning 需修复）。

- [ ] **Step 6: 提交**

```bash
git add lib/pages/book/book_form_page.dart
git commit -m "feat(book): 账本表单支持设置类型/年度/起止现金净值并展示实时现金净值"
```

---

### Task 10: 账本列表卡片与 BooksProvider 实时现金净值

**Files:**
- Modify: `lib/providers/books_provider.dart`
- Modify: `lib/pages/book/book_list_page.dart`

**Interfaces:**
- Consumes: `AccountBookService.getCurrentCashBalance`、`UserBookVO.bookType/yearlyYear`、l10n。
- Produces: `BooksProvider.cashBalances`（`Map<String, double>`）。

- [ ] **Step 1: 修改 `BooksProvider`**

新增：

```dart
  /// 年度账本实时现金净值缓存（bookId -> 净值）
  final Map<String, double> _cashBalances = {};
  Map<String, double> get cashBalances => _cashBalances;

  /// 重新加载单个账本的实时现金净值
  Future<void> _reloadCashBalance(String bookId) async {
    final value = await ServiceManager.accountBookService
        .getCurrentCashBalance(bookId);
    _cashBalances[bookId] = value;
    notifyListeners();
  }

  /// 加载所有年度账本的实时现金净值
  Future<void> _loadCashBalances() async {
    _cashBalances.clear();
    for (final book in _books) {
      if (book.bookType == BookType.yearly) {
        _cashBalances[book.id] = await ServiceManager.accountBookService
            .getCurrentCashBalance(book.id);
      }
    }
    notifyListeners();
  }
```

在构造函数 `EventBus.instance.on<ItemChangedEvent>((event) async {` 回调中替换空注释：

```dart
      final bookId = event.item.accountBookId;
      if (_cashBalances.containsKey(bookId)) {
        await _reloadCashBalance(bookId);
      }
```

在 `loadBooks` 中 `_books.addAll(result.data ?? []);` 之后调用 `await _loadCashBalances();`（若需要避免 loading 状态额外通知可接受）；`deleteBook` 成功后移除 `_cashBalances.remove(bookId)`。import `../enums/book_type.dart`。

- [ ] **Step 2: 修改 `book_list_page.dart`**

`_BookCard` 增加字段 `final double? cashBalance;`，构造加 `this.cashBalance,`。
调用处：

```dart
                  child: _BookCard(
                    book: book,
                    userId: AppConfigManager.instance.userId,
                    cashBalance: provider.cashBalances[book.id],
                    onEdit: () => _showAccountBookForm(context, book),
                  ),
```

在 `_BookCard` 的 metadata row 中 `_MetaBadge(currencySymbol)` 之后插入：

```dart
                            if (book.bookType == BookType.yearly &&
                                book.yearlyYear != null) ...[
                              const SizedBox(width: 8),
                              _MetaBadge(
                                icon: Icons.calendar_month_outlined,
                                text: '${book.yearlyYear}',
                              ),
                            ],
```

在 description 之后（metadata row 之前）插入现金净值行：

```dart
                        if (book.bookType == BookType.yearly &&
                            cashBalance != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${L10nManager.l10n.currentCashBalance}: ${book.currencySymbol.symbol}${cashBalance!.toStringAsFixed(2)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
```

import `../../enums/book_type.dart`。

- [ ] **Step 3: 编译检查**

Run: `flutter analyze lib/providers/books_provider.dart lib/pages/book/book_list_page.dart`
Expected: 无 error。

- [ ] **Step 4: 提交**

```bash
git add lib/providers/books_provider.dart lib/pages/book/book_list_page.dart
git commit -m "feat(book): 账本列表展示年度徽章与实时现金净值"
```

---

### Task 11: 统计页与 StatisticsProvider 实时现金净值

**Files:**
- Modify: `lib/providers/statistics_provider.dart`
- Modify: `lib/pages/tabs/statistics_tab.dart`

**Interfaces:**
- Consumes: `AccountBookService.getCurrentCashBalance`、`UserBookVO.bookType`（`booksProvider.selectedBook` 继承自 `UserBookVO`）、l10n。
- Produces: `StatisticsProvider.yearlyCashBalance`（`double?`）。

- [ ] **Step 1: 修改 `StatisticsProvider`**

新增字段与方法：

```dart
  /// 当前账本的实时现金净值（仅年度账本展示）
  double? _yearlyCashBalance;
  double? get yearlyCashBalance => _yearlyCashBalance;

  Future<void> loadYearlyCashBalance(String? bookId) async {
    if (bookId == null) {
      _yearlyCashBalance = null;
      notifyListeners();
      return;
    }
    try {
      _yearlyCashBalance =
          await AccountBookService().getCurrentCashBalance(bookId);
    } catch (_) {
      _yearlyCashBalance = null;
    }
    notifyListeners();
  }
```

在 `BookChangedEvent` 回调中追加 `loadYearlyCashBalance(event.book.id);`，在 `ItemChangedEvent` 回调中追加 `loadYearlyCashBalance(event.item.accountBookId);`。import `../services/account_book_service.dart`。

- [ ] **Step 2: 修改 `statistics_tab.dart` 的 `_buildStatisticsView`**

在 `BookStatisticCard` 之后插入（`import '../../widgets/common/common_card_container.dart';`、`import '../../enums/book_type.dart';`）：

```dart
        // 年度账本：实时现金净值
        if (booksProvider.selectedBook?.bookType == BookType.yearly)
          Padding(
            padding: EdgeInsets.only(bottom: spacing.formGroupSpacing),
            child: CommonCardContainer(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.account_balance_wallet_outlined,
                      size: 20, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(L10nManager.l10n.currentCashBalance,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  const Spacer(),
                  Text(
                    statisticsProvider.yearlyCashBalance == null
                        ? '--'
                        : '${booksProvider.selectedBook!.currencySymbol.symbol}${statisticsProvider.yearlyCashBalance!.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary),
                  ),
                ],
              ),
            ),
          ),
```

- [ ] **Step 3: 编译检查**

Run: `flutter analyze lib/providers/statistics_provider.dart lib/pages/tabs/statistics_tab.dart`
Expected: 无 error。

- [ ] **Step 4: 提交**

```bash
git add lib/providers/statistics_provider.dart lib/pages/tabs/statistics_tab.dart
git commit -m "feat(statistic): 统计页展示年度账本实时现金净值"
```

---

### Task 12: 账目表单 v2（`modern_item_form.dart`）开关与日期限制

**Files:**
- Modify: `lib/providers/item_form_provider.dart`
- Modify: `lib/pages/book/modern_item_form.dart`

**Interfaces:**
- Consumes: `BookDateGuard`、`ItemFormProvider.updateExcludeFromStats/updateExcludeFromStatsAndSave`（Task 4）、l10n。

- [ ] **Step 1: 修改 `ItemFormProvider` 默认日期与切换账本**

构造函数默认账目日期改为按账本年度收敛：

```dart
              accountDate: _defaultAccountDate(bookMeta),
```

新增私有静态方法（文件内放于 `ItemFormProvider` 类中或顶层）：

```dart
String _formatDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _defaultAccountDate(BookMetaVO bookMeta) {
  final clamped = BookDateGuard.clampDate(
      bookMeta.bookType, bookMeta.yearlyYear, DateTime.now());
  return _formatDate(clamped);
}
```

`changeBook(UserBookVO book)` 中，在更新 `accountBookId` 后，将日期收敛到新账本年度（保留时间）：

```dart
  void changeBook(UserBookVO book) {
    final parts = _item.accountDate.split(' ');
    final timePart = parts.length > 1 ? parts[1] : '00:00:00';
    final datePart = parts.first;
    final parsed = DateTime.tryParse(datePart);
    var date = datePart;
    if (parsed != null) {
      final clamped =
          BookDateGuard.clampDate(book.bookType, book.yearlyYear, parsed);
      date = _formatDate(clamped);
    }
    _item = _item.copyWith(
      accountBookId: book.id,
      fundId: book.defaultFundId ?? _item.fundId,
      accountDate: '$date $timePart',
    );
    notifyListeners();
  }
```

import `../utils/book_date_guard.dart`。

- [ ] **Step 2: 修改 `modern_item_form.dart` initState 默认日期**

`initState` 中 `if (widget.provider.isNew)` 的 `else` 分支：

```dart
      } else {
        final clamped = BookDateGuard.clampDate(
            widget.provider.bookMeta.bookType,
            widget.provider.bookMeta.yearlyYear,
            DateTime.now());
        _selectedDate = DateFormat('yyyy-MM-dd').format(clamped);
        _selectedTime = DateFormat('HH:mm').format(DateTime.now());
        widget.provider.item.updateDateTime(_selectedDate, '$_selectedTime:00');
      }
```

同时 `if (itemDate.contains(' '))` 分支的 `_selectedDate` 也应用一次 clamp（若预填日期越界）：

```dart
        final prefilledDate = DateTime.tryParse(itemDate.split(' ')[0]);
        _selectedDate = prefilledDate == null
            ? itemDate.split(' ')[0]
            : DateFormat('yyyy-MM-dd').format(BookDateGuard.clampDate(
                widget.provider.bookMeta.bookType,
                widget.provider.bookMeta.yearlyYear,
                prefilledDate));
```

- [ ] **Step 3: 修改 `_selectDate()` 限制范围**

```dart
  Future<void> _selectDate() async {
    final book = widget.provider.bookMeta;
    final first = BookDateGuard.firstDate(book.bookType, book.yearlyYear) ??
        DateTime(2000);
    final last = BookDateGuard.lastDate(book.bookType, book.yearlyYear) ??
        DateTime(2100);
    final initial = DateFormat('yyyy-MM-dd').parse(_selectedDate);
    final clampedInitial =
        initial.isBefore(first) ? first : (initial.isAfter(last) ? last : initial);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: clampedInitial,
      firstDate: first,
      lastDate: last,
    );

    if (picked != null) {
      setState(() {
        _selectedDate = DateFormat('yyyy-MM-dd').format(picked);
      });
      _onDateTimeChanged();
    }
  }
```

- [ ] **Step 4: 在 `_buildNotesSection` 顶部加「不计入收支」开关**

在 `_buildSectionDivider(...)` 与 `const SizedBox(height: 16),` 之间插入：

```dart
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(
            Icons.visibility_off_outlined,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
          title: Text(L10nManager.l10n.excludeFromStats,
              style: theme.textTheme.bodyMedium),
          value: provider.item.excludeFromStats,
          onChanged: (value) {
            if (widget.autoSave) {
              provider.updateExcludeFromStatsAndSave(value);
            } else {
              provider.updateExcludeFromStats(value);
            }
          },
        ),
```

- [ ] **Step 5: 编译检查**

Run: `flutter analyze lib/providers/item_form_provider.dart lib/pages/book/modern_item_form.dart`
Expected: 无 error（import `../../utils/book_date_guard.dart`）。

- [ ] **Step 6: 提交**

```bash
git add lib/providers/item_form_provider.dart lib/pages/book/modern_item_form.dart
git commit -m "feat(item): 新版账目表单支持不计入收支与年度账本日期限制"
```

---

### Task 13: 账目表单 v1（`item_add_page.dart` / `item_edit_page.dart`）开关与日期限制

**Files:**
- Modify: `lib/pages/book/item_add_page.dart`
- Modify: `lib/pages/book/item_edit_page.dart`

- [ ] **Step 1: `item_add_page.dart`**

1. `initState` 无预填日期的 else 分支：

```dart
        final clamped = BookDateGuard.clampDate(
            widget.provider.bookMeta.bookType,
            widget.provider.bookMeta.yearlyYear,
            DateTime.now());
        _selectedDate = DateFormat('yyyy-MM-dd').format(clamped);
        _selectedTime = DateFormat('HH:mm').format(DateTime.now());
        widget.provider.item.updateDateTime(_selectedDate, '$_selectedTime:00');
```

2. `_selectDate()` 参照 Task 12 Step 3 改为按 `widget.provider.bookMeta` 限制 `firstDate/lastDate` 并 clamp `initialDate`。

3. `build` 中 `// === 备注 ===` 的 `CommonTextFormField` 之前插入：

```dart
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(Icons.visibility_off_outlined,
                size: 20, color: colorScheme.onSurfaceVariant),
            title: Text(L10nManager.l10n.excludeFromStats,
                style: theme.textTheme.bodyMedium),
            value: provider.item.excludeFromStats,
            onChanged: provider.updateExcludeFromStats,
          ),
          SizedBox(height: spacing.formItemSpacing),
```

（`theme`、`colorScheme` 使用该 build 作用域已有变量；若作用域变量名不同，按方法内现有变量名调整。）

- [ ] **Step 2: `item_edit_page.dart`**

1. `_selectDate()` 参照 Task 12 Step 3 限制范围（`widget.provider.bookMeta`）。
2. `build` 中 `// === 备注 ===` 的 `CommonTextFormField` 之前插入：

```dart
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(Icons.visibility_off_outlined,
                size: 20, color: colorScheme.onSurfaceVariant),
            title: Text(L10nManager.l10n.excludeFromStats,
                style: theme.textTheme.bodyMedium),
            value: provider.item.excludeFromStats,
            onChanged: (value) => provider.updateExcludeFromStatsAndSave(value),
          ),
          SizedBox(height: spacing.formItemSpacing),
```

3. import `../../utils/book_date_guard.dart`。

- [ ] **Step 3: 编译检查**

Run: `flutter analyze lib/pages/book/item_add_page.dart lib/pages/book/item_edit_page.dart`
Expected: 无 error。

- [ ] **Step 4: 提交**

```bash
git add lib/pages/book/item_add_page.dart lib/pages/book/item_edit_page.dart
git commit -m "feat(item): 旧版账目表单支持不计入收支与年度账本日期限制"
```

---

### Task 14: 账目卡片标识 + 列表日小计排除

**Files:**
- Modify: `lib/widgets/book/item_tile_timeline.dart`
- Modify: `lib/widgets/book/item_tile_advance.dart`
- Modify: `lib/widgets/book/items_list_view.dart:110-130`
- Modify: `lib/widgets/book/item_list_advance.dart:235-255`
- Modify: `lib/widgets/book/item_list_calendar.dart:232-250`

- [ ] **Step 1: 列表日小计跳过被排除账目**

- `items_list_view.dart` 的 `_getItemsWithDateHeaders` 循环内，`for (final item in dailyItems) {` 之后第一行加：

```dart
          if (item.excludeFromStats) continue;
```

- `item_list_advance.dart` 对应循环（`if (AccountItemType.fromCode(item.type) == AccountItemType.income)` 之前）加 `if (item.excludeFromStats) continue;`。
- `item_list_calendar.dart` 的 `for (var item in items) {`（`if (item.amount > 0)` 之前）加 `if (item.excludeFromStats) continue;`。

- [ ] **Step 2: 账目卡片显示标识**

`item_tile_timeline.dart` 的 `_buildHeader` 中金额 `Text` 附近，当 `item.excludeFromStats` 为 true 时显示图标（可放在金额之前的 Row 子项）：

```dart
              if (item.excludeFromStats)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Tooltip(
                    message: L10nManager.l10n.excludeFromStats,
                    child: Icon(Icons.visibility_off_outlined,
                        size: 14, color: colorScheme.onSurfaceVariant),
                  ),
                ),
```

import `../../manager/l10n_manager.dart`（若尚未 import）。

`item_tile_advance.dart`：在 `Text('${item.amount > 0 ? "+" : ""}${item.amount.toStringAsFixed(2)}', ...)` 之前（同一 `Row` 内）插入：

```dart
                        if (item.excludeFromStats)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Tooltip(
                              message: L10nManager.l10n.excludeFromStats,
                              child: Icon(Icons.visibility_off_outlined,
                                  size: 14, color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ),
```

（`item_tile_advance.dart` 已 import `l10n_manager.dart`。）

- [ ] **Step 3: 编译检查**

Run: `flutter analyze lib/widgets/book/item_tile_timeline.dart lib/widgets/book/item_tile_advance.dart lib/widgets/book/items_list_view.dart lib/widgets/book/item_list_advance.dart lib/widgets/book/item_list_calendar.dart`
Expected: 无 error。

- [ ] **Step 4: 提交**

```bash
git add lib/widgets/book/item_tile_timeline.dart lib/widgets/book/item_tile_advance.dart lib/widgets/book/items_list_view.dart lib/widgets/book/item_list_advance.dart lib/widgets/book/item_list_calendar.dart
git commit -m "feat(item): 账目列表展示不计收支标识且小计排除相关账目"
```

---

### Task 15: 其他账目创建入口日期限制（退款 / 债务还款）

**Files:**
- Modify: `lib/pages/book/refund_form_page.dart`
- Modify: `lib/pages/book/debt_payment_page.dart`

- [ ] **Step 1: `refund_form_page.dart`**

1. `initState` 初始化日期：

```dart
    final now = DateTime.now();
    final clamped = BookDateGuard.clampDate(
        widget.bookMeta.bookType, widget.bookMeta.yearlyYear, now);
    _selectedDate = DateFormat('yyyy-MM-dd').format(clamped);
    _selectedTime = DateFormat('HH:mm').format(now);
```

2. `_selectDate()` 参照 Task 12 Step 3，用 `widget.bookMeta` 计算 `first/last` 并 clamp `initialDate`。
3. import `../../utils/book_date_guard.dart`。

- [ ] **Step 2: `debt_payment_page.dart`**

1. `initState`：

```dart
    final now = DateTime.now();
    final clamped = BookDateGuard.clampDate(
        widget.book.bookType, widget.book.yearlyYear, now);
    _selectedDate = DateFormat('yyyy-MM-dd').format(clamped);
    _selectedTime = DateFormat('HH:mm').format(now);
```

2. `_selectDate()` 参照 Task 12 Step 3，用 `widget.book` 计算 `first/last` 并 clamp `initialDate`（保留现有 `builder` 主题包装）。
3. import `../../utils/book_date_guard.dart`。

- [ ] **Step 3: 编译检查**

Run: `flutter analyze lib/pages/book/refund_form_page.dart lib/pages/book/debt_payment_page.dart`
Expected: 无 error。

- [ ] **Step 4: 提交**

```bash
git add lib/pages/book/refund_form_page.dart lib/pages/book/debt_payment_page.dart
git commit -m "feat: 退款与债务还款日期选择遵循年度账本限制"
```

---

### Task 16: 全量验证

**Files:** 无新增。

- [ ] **Step 1: 静态检查**

Run: `flutter analyze`
Expected: 无新增 error / warning（项目原有 info 若存在需确认非本次引入）。

- [ ] **Step 2: 运行全部测试**

Run: `flutter test`
Expected: 全部 PASS（含既有测试与本次新增测试）。

- [ ] **Step 3: 手动检查清单（运行 App 验证）**

- 新建年度账本（选 2026、起始净值 1000）→ 保存返回列表：卡片显示 2026 徽章与实时现金净值。
- 进入该账本记一笔 2026 年内支出 → 实时现金净值减少；记一笔标记「不计入收支」的支出 → 净值不变，统计页/账本列表日小计不变，卡片显示不计收支图标。
- 新增账目时日期选择器只能选 2026 年；2027 年日期不可选。
- 编辑历史超范围账目（可先选普通账本记一笔 2024 年账目，再将其改年度账本 2026）→ 可正常编辑保留原日期；改为 2027 年保存被拒。
- 编辑已设置类型的账本 → 类型与年度只读；起止现金净值可修改/清空并可保存。
- 统计页切换到该年度账本 → 顶部显示实时现金净值。
- 固定收支在年度账本中跨年不生成。

- [ ] **Step 4: 提交收尾（如手动验证发现修复）**

```bash
git add -A
git commit -m "fix: 年度账本功能验证问题修复"
```

---

## 备注（实现时需按实际代码微调）

- `UserMonthlyStatisticVO` / `MonthlyReportVO` 字段名以 `lib/models/vo/statistic_vo.dart` 与 `lib/models/vo/monthly_report_vo.dart` 实际定义为准。
- `CommonSegmentedButton` 的泛型与 `ButtonSegment` 类型按 `lib/widgets/common/common_segmented_button.dart` 现有实现。
- `SwitchListTile` 的 `theme`/`colorScheme` 变量名按各页面方法作用域现有变量名。
- `book_item.builder.dart` 与 `bohe_data.import.dart` 相对 import 路径按文件位置调整。
- `test` 中 `NativeDatabase.memory()` 与 `DatabaseManager.setDbForTest` 用法参考现有 `test/providers/period_record_provider_test.dart`。
