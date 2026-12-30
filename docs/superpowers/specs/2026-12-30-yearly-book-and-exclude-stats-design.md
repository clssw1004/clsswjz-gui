# 年度账本与账目「不计入收支」设计方案

## 一、背景与目标

现有账本无类型区分，任何账本都可以记录任意日期的账目。部分用户希望用账本做「年度预算/年度理财」管理：一个账本只记录某一个自然年度的收支，并跟踪年度内的现金净值变化。

同时，部分账目（如内部转账记录、垫付、代记）不希望计入收支统计，但需要保留在账本列表中。

本设计包含两个相互独立但共享部分统计口径的能力：

1. **账本类型**：新增 `年度账本 (YEARLY)` 与 `普通账本 (NORMAL)` 两种类型；年度账本绑定一个自然年度、可设置起始/结束现金净值、限制账目日期只能落在该年度内，并提供实时现金净值。
2. **账目「不计入收支」标识**：账目新增 bool 字段，为 true 时该账目不计入任何收支统计及实时现金净值。

## 二、需求与决策结论

| # | 决策点 | 结论 |
|---|--------|------|
| 1 | 实时现金净值口径 | `起始现金净值 + Σ(未标记排除的收入/支出账目带符号金额)`，**不计入转账/债务等 transfer 类型账目**（与统计结余口径一致；债务可跨年，不参与年度收支净值） |
| 2 | 账本类型/年份锁定 | 设置为一次性操作，设置后锁定不可修改；**锁定规则集中到单一校验点**（服务层 helper），不在数据库层加硬约束，方便后期放开 |
| 3 | 历史超范围账目的编辑 | 已发生（超范围）账目可正常编辑；但不允许把账目日期改到账本年度之外的另一个自然年 |
| 4 | 实时现金净值展示位置 | 账本列表卡片、账本编辑页、统计页顶部 |
| 5 | 不计入收支对笔数/天数的影响 | 所有金额统计 + 月报笔数排除；`getUserStatisticInfo` 的账目数/记账天数保持不变 |
| 6 | 固定收支自动生成跨年日期 | 年度账本中目标日期超出年度则跳过不生成 |
| 7 | 数据导入（波荷等） | 允许导入任意日期账目，不受年度限制；导入产生的账目 `excludeFromStats` 默认 false |

### 2.1 功能规则细则

**账本类型**
- 创建账本时必选类型（默认普通账本），年度账本必须选择年份；起始/结束现金净值可在创建时填写，也可留空后续补填。
- 历史账本（`bookType` 为 null）编辑时可一次性设置类型 + 年份，保存后锁定。
- 已设置类型的账本编辑时，类型与年份只读展示；年度账本的起始/结束现金净值可随时修改或清空。
- 普通账本不保存年度相关字段（`yearlyYear` / `openingCashBalance` / `closingCashBalance` 为 null）。

**年度账本日期限制**
- 合法范围：`accountDate` 的年份等于 `yearlyYear`（`yyyy-MM-dd HH:mm:ss` 格式，取前 4 位比对）。
- 新增账目：数据层严格校验，日期不在年度内直接失败。
- 编辑账目：仅当日期被改到另一个自然年时拒绝；原日期已是超范围的历史账目可保留原日期，也可改到账本年度内，可编辑其他字段。
- 数据层校验覆盖所有 Driver 入口；固定收支自动生成跳过超范围日期；导入流程不经过该校验（或显式跳过校验）。
- **转账/债务（TRANSFER）类账目豁免年度日期校验**：债务可跨年（如 2025 年借入、2026/2027 年还款），债务创建、还款/收款及转账账目编辑均不受账本年度限制；普通收支账目仍严格受年度范围限制。

**实时现金净值**
- 计算值，不落库：`openingCashBalance(缺省 0) + Σ amount`，条件 `account_book_id = bookId AND exclude_from_stats = false AND type IN ('INCOME','EXPENSE')`，按现有金额符号约定（支出为负、收入为正）直接求和。
- 不计入转账/债务（TRANSFER）类账目：`实时现金净值 = 起始现金净值 + 统计结余（全部时间）`。
- 仅年度账本展示。
- 刷新时机：账目增删改（`ItemChangedEvent`）、账本修改（`BookChangedEvent`）后重算。

**账目「不计入收支」**
- 默认 false；创建/编辑账目时可切换。
- 为 true 时：不计入 `StatisticService` 全部统计、`MonthlyReportService` 全部统计（含笔数）、账目列表页的日/月小计、实时现金净值。
- 账目列表仍正常展示，并带「不计收支」标识。

## 三、数据结构设计

### 3.1 枚举

新增 `lib/enums/book_type.dart`：

```dart
enum BookType {
  normal('NORMAL'),
  yearly('YEARLY');

  final String code;
  const BookType(this.code);

  static BookType? fromCode(String? code) {
    if (code == null) return null;
    return BookType.values.where((t) => t.code == code).firstOrNull;
  }
}
```

注意 `fromCode(null)` 返回 null（区分「未设置」与默认值），与 `AccountItemType.fromCode` 的兜底不同。

### 3.2 账本表 `account_book_table`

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

字段命名说明：

| 数据库列 | Dart 字段 | UI 文案（中文） | 英文 |
|----------|-----------|-----------------|------|
| `book_type` | `bookType` | 账本类型 | Book type |
| `yearly_year` | `yearlyYear` | 年度 | Year |
| `opening_cash_balance` | `openingCashBalance` | 起始现金净值 | Opening cash balance |
| `closing_cash_balance` | `closingCashBalance` | 结束现金净值 | Closing cash balance |
| （计算值） | `currentCashBalance` | 实时现金净值 | Current cash balance |

`AccountBookTable.toCreateCompanion` 新增 `String? bookType, int? yearlyYear, double? openingCashBalance, double? closingCashBalance`；
`toUpdateCompanion` 新增同名参数，但参数类型为 `Value<String?>? bookType`、`Value<int?>? yearlyYear`、`Value<double?>? openingCashBalance`、`Value<double?>? closingCashBalance`（默认 absent）。原因：现有 `toUpdateCompanion` 使用 `Value.absentIfNull(...)` 无法把可空字段清回 null，四个新字段必须显式区分「不改」（`const Value.absent()`）与「清空」（`Value(null)`），调用方按需传值：

- 普通账本：`yearlyYear/openingCashBalance/closingCashBalance` 传入 `Value(null)` 清空（用于历史账本选普通账本的场景）。
- 年度账本：起始/结束净值始终显式写入（允许清空）；`bookType` / `yearlyYear` 仅在满足锁定规则时才允许写入（见 4.3）。

`toJsonString` 追加四个字段（同步日志必须携带）。

### 3.3 账目表 `account_item_table`

```dart
/// 不计入收支标识：true 时不计入任何收支统计与实时现金净值
BoolColumn get excludeFromStats =>
    boolean().named('exclude_from_stats').withDefault(const Constant(false))();
```

与现有 `AccountBookTable.isRemoved` 的 BoolColumn 写法一致（SQLite 存 0/1）。

`AccountItemTable.toCreateCompanion` 新增 `bool excludeFromStats = false`；`toUpdateCompanion` 新增 `bool? excludeFromStats`（`Value.absentIfNull` 语义可用，因为 false 非 null，需要注意用 `excludeFromStats == null ? const Value.absent() : Value(excludeFromStats)` 避免 `absentIfNull` 没问题——false 不是 null，可直接用 `Value.absentIfNull(excludeFromStats)`）。`toJsonString` 追加 `excludeFromStats`。

### 3.4 数据库迁移

`lib/database/database.dart`：

- `schemaVersion` 21 → 22。
- `onUpgrade` 追加：

```dart
if (from < 22) {
  // 版本21到版本22的迁移：
  // account_book_table 新增账本类型/年度/起止现金净值
  // account_item_table 新增 exclude_from_stats
  try {
    await m.addColumn(accountBookTable, accountBookTable.bookType);
    await m.addColumn(accountBookTable, accountBookTable.yearlyYear);
    await m.addColumn(accountBookTable, accountBookTable.openingCashBalance);
    await m.addColumn(accountBookTable, accountBookTable.closingCashBalance);
    await m.addColumn(accountItemTable, accountItemTable.excludeFromStats);
  } catch (_) {
    // 列已存在时忽略
  }
}
```

- 运行 `build_runner` 重新生成 `database.g.dart`。

## 四、模型、服务与接口设计

### 4.1 Driver 接口（`lib/drivers/data_driver.dart`）

```dart
// createBook
Future<OperateResult<String>> createBook(String userId, {
  ...,
  String? bookType,           // 新增：NORMAL / YEARLY
  int? yearlyYear,            // 新增
  double? openingCashBalance, // 新增
  double? closingCashBalance, // 新增
});

// updateBook
Future<OperateResult<void>> updateBook(String userId, String bookId, {
  ...,
  String? bookType,
  int? yearlyYear,
  double? openingCashBalance,
  double? closingCashBalance,
});

// createItem
Future<OperateResult<String>> createItem(String userId, String bookId, {
  ...,
  bool excludeFromStats = false, // 新增
});

// updateItem
Future<OperateResult<void>> updateItem(String userId, String bookId, String itemId, {
  ...,
  bool? excludeFromStats, // 新增
});
```

新增参数全部可选/带默认值，现有调用方不受影响。

### 4.2 LogBuilder 与同步

- `BookCULog.create / update` 透传新字段；`BookCULog.fromCreateLog` 使用 `AccountBook.fromJson(data).toCompanion(true)`（新列可空，旧日志缺键为 null，天然兼容）；`BookCULog.fromUpdateLog` 必须逐字段取出并传给 `BookCULog.update`。
- `ItemCULog.create / update` 透传 `excludeFromStats`；`ItemCULog.fromCreateLog` 在 `AccountItem.fromJson` 之前补 `data['excludeFromStats'] ??= false`（Drift 生成的 `fromJson` 对非空 bool 列缺键会抛错，历史日志无该字段；参考 `BookCULog.fromCreateLog` 对 `isRemoved` 的处理）；`ItemCULog.fromUpdateLog` 读取 `data['excludeFromStats']` 传给 `update`。
- `LogDataDriver.createBook/updateBook/createItem/updateItem` 透传。

### 4.3 账本类型锁定规则（集中式，便于后期放开）

在 `AccountBookService` 中集中提供规则方法，UI 与 Driver 都只调用它们：

```dart
/// 是否允许设置/修改账本类型（当前规则：仅历史未设置账本可设置一次）
bool canEditBookType(AccountBook book) => book.bookType == null;

/// 是否允许设置/修改年度（当前规则：与类型一致，仅未设置时可改）
bool canEditBookYear(AccountBook book) => book.bookType == null;
```

- `LogDataDriver.updateBook` 中校验：`bookType` / `yearlyYear` 满足 `canEditBookType/canEditBookYear` 才写入；已锁定账本即使传了不同的类型/年份也忽略（或返回失败，推荐返回失败提示，避免静默）。
- 校验衔接：年度账本要求 `yearlyYear != null`（建议范围 1970–2100）；普通账本强制清空 `yearlyYear/openingCashBalance/closingCashBalance`。
- 未来放开时只需修改这两个 helper 及其对应的 Driver 校验分支，不涉及表结构变更。

### 4.4 年度账本日期校验

新增 `lib/utils/book_date_guard.dart`，只依赖账本对象：

```dart
class BookDateGuard {
  /// 账本是否年度账本
  static bool isYearly(AccountBook? book) =>
      BookType.fromCode(book?.bookType) == BookType.yearly;

  /// 日期年份是否在年度账本允许范围内
  static bool isDateInBookYear(AccountBook book, String accountDate) {
    final year = book.yearlyYear;
    if (!isYearly(book) || year == null) return true;
    return accountDate.length >= 4 &&
        accountDate.substring(0, 4) == year.toString().padLeft(4, '0');
  }

  /// 新增账目校验
  static String? validateCreate(AccountBook? book, String accountDate) {
    if (book == null || isDateInBookYear(book, accountDate)) return null;
    return 'dateOutsideBookYear'; // 由调用方映射 l10n
  }

  /// 编辑账目校验：仅当日期被改到另一个自然年时拒绝；
  /// 保留原日期或改到账本年度内均允许
  static String? validateUpdate(
      AccountBook? book, String newDate, String oldDate) {
    if (book == null || newDate == oldDate) return null;
    if (isDateInBookYear(book, newDate)) return null;
    // 原日期本身就在年度外（历史账目）且仍在原年份：允许保留/不改年份
    if (newDate.substring(0, 4) == oldDate.substring(0, 4)) return null;
    return 'dateOutsideBookYear';
  }
}
```

接入点：

- `LogDataDriver.createItem`：查账本 → `BookDateGuard.validateCreate` 失败则 `OperateResult.failWithMessage`。
- `LogDataDriver.updateItem`：`accountDate != null` 时查原账目与账本 → `validateUpdate` 失败则 fail。
- `recurring_config_service.dart`：自动/手动生成前判断 `isDateInBookYear`，超范围直接跳过本次生成（返回 'skip'）。
- 导入（`lib/import/bohe/bohe_data.import.dart`）：不经过上述校验（直接调用 Driver 时需一个跳过校验的入口，或在导入完成后再写。实现时在 `LogDataDriver` 内部对导入走 `ItemCULog.create(...).execute()`，而非 `createItem`——当前导入代码调用的是 `DriverFactory.driver.createItem`，所以需要在 `createItem` 增加可选 `bool skipBookDateGuard = false` 或在导入代码中改用 `ItemCULog` 直接落库；优先采用 `ItemCULog` 直写，避免污染对外接口）。

UI 层日期选择器：

- 账本为年度账本时 `showDatePicker` 的 `firstDate = DateTime(year, 1, 1)`、`lastDate = DateTime(year, 12, 31)`。
- 新增账目初始日期：今天在年度内用今天，否则 clamp 到年度内（如 `DateTime(year, 1, 1)` 或 `DateTime(year, 12, 31)`）。
- 编辑历史超范围账目时，初始日期为原日期，`showDatePicker` 初始值需合法（若原日期超出范围，选择器仍限制在年度内，用户不改日期则保留原值）。

### 4.5 实时现金净值计算

在 `AccountBookService` 新增：

```dart
/// 计算年度账本的实时现金净值：起始现金净值 + Σ(未标记排除的收入/支出账目金额)
/// 转账/债务（TRANSFER）类账目不计入（与统计结余口径一致；债务可跨年，不参与年度收支净值）
Future<double> getCurrentCashBalance(String bookId) async {
  final book = await DaoManager.bookDao.findById(bookId);
  if (book == null) return 0;
  final opening = book.openingCashBalance ?? 0;
  final query = DatabaseManager.db.selectOnly(DatabaseManager.db.accountItemTable)
    ..addColumns([DatabaseManager.db.accountItemTable.amount.sum()])
    ..where(DatabaseManager.db.accountItemTable.accountBookId.equals(bookId) &
        DatabaseManager.db.accountItemTable.excludeFromStats.equals(false));
  final row = await query.getSingle();
  final sum = row.read(DatabaseManager.db.accountItemTable.amount.sum()) ?? 0.0;
  return opening + sum;
}
```

- 普通账本不展示该值。
- 展示数据加载：
  - `BooksProvider`：`loadBooks` 后为年度账本批量计算并缓存（`Map<String, double> cashBalances`）；监听 `ItemChangedEvent`（账目所属账本）与 `BookChangedEvent` 刷新对应账本。
  - `StatisticsProvider`：监听 `BookChangedEvent` / `ItemChangedEvent` 刷新当前账本的实时现金净值（如 `yearlyCashBalance` 字段 + `loadYearlyCashBalance(bookId)`）。
  - `BookFormPage`：编辑年度账本时展示实时现金净值（只读），起始/结束值为输入框。

### 4.6 「不计入收支」统计排除

统一过滤条件：`db.accountItemTable.excludeFromStats.equals(false)`。

**`lib/services/statistic_service.dart`（全部方法）**
- `getLastDayStatistic`：查找 lastDay 的子查询、income/refund/expense 三条聚合查询。
- `getCurrentMonthStatistic`：income/refund/expense 三条聚合查询。
- `getAllTimeStatistic`：income/refund/expense 三条聚合查询。
- `statisticGroupByCategory`：income/expense 两条分组查询（`refundSubQuery` 是"原始支出"判定子查询，本身不必追加过滤；被统计行过滤即可）。
- `getCurrentMonthDailyStatistic`：dateQuery 及每天的 income/expense/refund 查询。
- `getCurrentMonthUserStatistic`：income/expense 分组查询。
- `getCurrentMonthProjectStatistic`：income/expense 分组查询。

**`lib/services/monthly_report_service.dart`（全部查询）**
- `_querySum`、`_queryCount`、`_queryCategoryExpenses`、`_queryDailyStats`、`_queryExpenseItems`、`_queryMonthlyTrend`（含月度趋势中每日/每月的 sum 查询）统一加过滤。

**账目列表页内存小计**
- `lib/widgets/book/items_list_view.dart`、`lib/widgets/book/item_list_advance.dart`、`lib/widgets/book/item_list_calendar.dart`：累加 `currentIncome/currentExpense/income/expense` 时跳过 `item.excludeFromStats == true` 的账目；日期分组/展示仍包含该账目。

**不排除**
- `getUserStatisticInfo`（用户账本数、账目数、记账天数）保持现状。

### 4.7 VO 与模型

**`UserBookVO`（`lib/models/vo/user_book_vo.dart`）** 新增字段：
- `BookType? bookType`、`int? yearlyYear`、`double? openingCashBalance`、`double? closingCashBalance`
- `fromAccountBook` / `toAccountBook` 透传；`BookMetaVO` 构造函数透传。

**`UserItemVO`（`lib/models/vo/user_item_vo.dart`）** 新增字段：
- `bool excludeFromStats`（默认 false），构造函数、`fromAccountItem`、`toAccountItem`、`copyWith` 透传。

**`ItemFormProvider`**：
- 新增 `updateExcludeFromStats(bool value)` 与 `updateExcludeFromStatsAndSave(bool value)`（走 `partUpdate(excludeFromStats: value)`）；`create()` 传 `excludeFromStats: _item.excludeFromStats`。

## 五、UI 设计

### 5.1 账本表单 `book_form_page.dart`

在基础信息 Hero 区块下方新增「账本类型」区块（`CommonCardContainer`）：

- **创建模式**：类型选择（两项分段/单选：普通账本 / 年度账本，默认普通账本）。选择年度账本后展开：
  - 年份选择（下拉或年份选择器，默认当前年）
  - 起始现金净值（数字输入，可空，允许负数）
  - 结束现金净值（数字输入，可空，允许负数）
- **编辑模式**：
  - `book.bookType == null`（历史账本）：同上可编辑，并显示提示文案「设置后不可修改」。
  - 已设置类型：只读展示类型徽章与年度；年度账本继续展示起始/结束现金净值输入框（可修改、可清空），以及只读的「实时现金净值」。
- 保存时 `create()/update()` 把新字段传给 Driver。
- 输入校验：年份必选且范围合理；净值为数字（允许负号与小数，空字符串表示 null）。

### 5.2 账本列表 `book_list_page.dart`

`_BookCard`：
- 年度账本显示「年度 2026」小徽章（与现有 `SharedBadge` 风格一致的轻量标签）。
- 年度账本显示「实时现金净值」行（从 `BooksProvider.cashBalances[book.id]` 取，未加载完成显示占位/不显示）。
- 普通账本不显示上述内容。

### 5.3 统计页 `statistics_tab.dart`

- 当前选中账本为年度账本时，在顶部汇总区域增加「实时现金净值」展示（数据来自 `StatisticsProvider`）；普通账本不显示。

### 5.4 账目表单（`modern_item_form.dart` v2、`item_add_page.dart` / `item_edit_page.dart` v1）

- 新增「不计入收支」开关（`SwitchListTile` 或现有开关组件，放在备注/附件区域之前或标签/项目区域附近）；新增模式修改本地 state，编辑模式/自动保存模式调用 `updateExcludeFromStatsAndSave`。
- 日期选择器按 4.4 限制年度范围；账本年度信息从 `provider.bookMeta`（`BookMetaVO` 继承 `UserBookVO` 的 `bookType/yearlyYear`）读取。
- 若账本为年度账本且当前选中日期越界（编辑历史账目），在日期徽章旁可给轻量提示，但允许保留原日期。

### 5.5 账目卡片标识

- `item_tile_timeline.dart`、`item_tile_advance.dart`、`item_tile_advance` 对应的列表卡片：当 `item.excludeFromStats == true` 时显示一个小图标/标签（如 `Icons.visibility_off_outlined` + 「不计收支」），金额颜色可弱化（`onSurfaceVariant`）。

### 5.6 其他账目创建入口

- `refund_form_page.dart`、`debt_payment_page.dart`：日期选择器同样受账本年度限制（读取 `bookMeta`）。
- `fuel_record_form_page.dart`：预填账目最终进入记账表单，由表单日期选择器限制。
- `recurring_config_service.dart`：生成日期越界跳过。
- `import/bohe/bohe_data.import.dart`：改用 `ItemCULog.create(...).execute()` 或跳过日期校验，允许导入任意日期。

### 5.7 国际化

`lib/l10n/app_zh.arb` / `app_en.arb` / `app_zh_Hant.arb` 新增键（示例）：
- `bookType`、`normalBook`、`yearlyBook`、`bookYear`、`bookTypeLockedHint`、`bookTypeLockedTip`
- `openingCashBalance`、`closingCashBalance`、`currentCashBalance`
- `excludeFromStats`、`notCountedInStatsBadge`
- `dateOutsideBookYearError`
- 中文/繁体/英文三语同步。

## 六、同步与兼容性

1. 新字段通过 `toJsonString` 写入 `operateData`，`fromLog` 回放还原。
2. 旧客户端收到新字段日志：`fromJson` 只读取已知键，忽略未知键，不报错。
3. 本端收到旧日志：账本新字段可空，缺键为 null；账目 `excludeFromStats` 通过 `??= false` 兜底。
4. 跨端场景：旧版本客户端编辑账本不会清掉新字段（旧客户端 `fromUpdateLog` 不认识的字段不写）；但旧客户端编辑账目不会带回 `excludeFromStats` → `fromUpdateLog` 传 null → 保持原值不变（absent）。
5. 普通/年度账本类型由服务端日志同步到其他成员设备；非创建者成员看到账本类型只读。

## 七、测试

- `test/utils/book_date_guard_test.dart`：年度账本/普通账本、新增越界拒绝、编辑跨年拒绝、编辑到年度内允许、历史超范围账目保留原日期允许。
- `test/services/statistic_service_test.dart`（若已有或新建）：`excludeFromStats=true` 账目不计入各统计汇总与分类统计；现金净值计算含排除过滤与起始值。
- `test/services/monthly_report_service_test.dart`（可选）：排除账目不影响月报汇总与笔数。
- 注意现有数据库测试若使用内存数据库，迁移逻辑覆盖 from=21 → 22 添加列。

## 八、影响文件清单

**数据层**
- `lib/database/tables/account_book_table.dart`
- `lib/database/tables/account_item_table.dart`
- `lib/database/database.dart`（schemaVersion + 迁移）
- `lib/database/database.g.dart`（重新生成）
- `lib/enums/book_type.dart`（新增）

**模型 / VO**
- `lib/models/vo/user_book_vo.dart`
- `lib/models/vo/book_meta.dart`
- `lib/models/vo/user_item_vo.dart`

**Driver / 同步**
- `lib/drivers/data_driver.dart`
- `lib/drivers/special/log.data_driver.dart`
- `lib/drivers/special/log/builder/book.builder.dart`
- `lib/drivers/special/log/builder/book_item.builder.dart`
- `lib/utils/book_date_guard.dart`（新增）

**服务 / Provider**
- `lib/services/account_book_service.dart`（锁定规则 helper、实时现金净值计算）
- `lib/services/statistic_service.dart`（全部统计过滤）
- `lib/services/monthly_report_service.dart`（全部统计过滤）
- `lib/services/recurring_config_service.dart`（跨年跳过）
- `lib/providers/books_provider.dart`（现金净值缓存与刷新）
- `lib/providers/statistics_provider.dart`（现金净值加载与刷新）
- `lib/providers/item_form_provider.dart`（excludeFromStats 状态与保存）

**UI**
- `lib/pages/book/book_form_page.dart`
- `lib/pages/book/book_list_page.dart`
- `lib/pages/tabs/statistics_tab.dart`
- `lib/pages/book/modern_item_form.dart`
- `lib/pages/book/item_add_page.dart`
- `lib/pages/book/item_edit_page.dart`
- `lib/pages/book/refund_form_page.dart`
- `lib/pages/book/debt_payment_page.dart`
- `lib/widgets/book/item_tile_timeline.dart`、`item_tile_advance.dart`
- `lib/widgets/book/items_list_view.dart`、`item_list_advance.dart`、`item_list_calendar.dart`
- `lib/import/bohe/bohe_data.import.dart`

**国际化**
- `lib/l10n/app_zh.arb`、`app_en.arb`、`app_zh_Hant.arb`

## 九、明确不做（YAGNI）

- 不做账本类型/年份的后期解锁开关（只把锁定判断集中到 helper，后续放开成本低）。
- 不做结束现金净值自动计算或对账差异提示。
- 不做账本级别的年度统计报表扩展（月报仅做排除过滤）。
- 不做「不计入收支」筛选条件（账目列表可暂不提供按该字段筛选）。
- 不做普通账本的现金净值展示。
