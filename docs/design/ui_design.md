# 全局 UI 设计规范

## 一、背景

本规范定义 Clsswjz 应用的全局 UI 设计体系，统一主题、间距、组件等视觉规范。所有新功能开发应遵循此规范，确保 UI 一致性。

## 二、主题系统

### 2.1 主题架构

```
MaterialApp
  ├── theme: getLightTheme()      ← 亮色主题
  ├── darkTheme: getDarkTheme()   ← 暗色主题
  └── themeMode: system/light/dark
```

主题通过 `ThemeProvider`（`lib/providers/theme_provider.dart`）管理，支持：
- 主题模式（亮色/暗色/跟随系统）
- 主题色（ColorScheme.fromSeed 基于选择色生成）
- 字体大小（4 档：较小 0.85 / 默认 1.0 / 较大 1.15 / 最大 1.3）
- 圆角大小（4 档：无 0 / 小 4 / 中 8 / 大 12）
- Material 3 开关

### 2.2 主题扩展

```dart
// 注册在 ThemeData.extensions 中
extensions: [
  ThemeSpacing.fromScreenSize(context),  // 自适应间距
  ThemeRadius(radius: radius),           // 全局圆角
],
```

**⚠️ 新功能注意事项：**
- `ThemeSpacing` 通过 `Theme.of(context).spacing` 获取
- `ThemeRadius` 通过 `Theme.of(context).extension<ThemeRadius>()?.radius ?? 8` 获取
- 不应使用 `Theme.of(context).extension<ThemeRadius>()` 直接取值（可能为 null）

### 2.3 颜色使用规范

| 用途 | Token | 示例 |
|------|-------|------|
| 主色/品牌色 | `colorScheme.primary` | 按钮、选中态、链接 |
| 主色容器 | `colorScheme.primaryContainer` | 选中背景、徽章 |
| 次要色 | `colorScheme.secondary` | FAB 次要操作 |
| 背景色 | `colorScheme.surface` | 页面背景、卡片背景 |
| 表面色变体 | `colorScheme.surfaceContainerHighest` | 卡片背景替代、输入框填充 |
| 文本主色 | `colorScheme.onSurface` | 主要文字 |
| 文本次色 | `colorScheme.onSurfaceVariant` | 辅助文字、说明 |
| 边框色 | `colorScheme.outlineVariant` | 卡片边框、分隔线 |
| 遮罩层 | `colorScheme.scrim.withAlpha(31)` | 弹窗背景遮罩 |
| 错误色 | `colorScheme.error` | 验证错误 |

**禁止：**
- ❌ 使用 `Colors.xxx` 直接硬编码颜色
- ❌ 使用 `withOpacity()` — 改用 `withAlpha()` 或 `withValues(alpha:)`
- ❌ 使用 `Color(0xFF....)` 直接创建颜色

**允许：**
- ✅ 使用 `colorScheme.xxx` 系列
- ✅ 使用 `theme.spacing` 系列
- ✅ `Colors.transparent`（特殊场景，如 Material 容器背景）

### 2.4 暗色主题

**暗色主题与亮色主题必须配对配置**。目前暗色主题已补全以下配置：

```dart
// getDarkTheme() 必须包含与 getLightTheme() 对应的组件配置
scaffoldBackgroundColor: colorScheme.surface,
canvasColor: colorScheme.surface,
cardColor: colorScheme.surface,
appBarTheme: AppBarTheme(backgroundColor: Colors.transparent, ...),
navigationBarTheme: NavigationBarThemeData(backgroundColor: ..., ...),
bottomSheetTheme: BottomSheetThemeData(backgroundColor: ..., ...),
popupMenuTheme: PopupMenuThemeData(color: ..., ...),
snackBarTheme: SnackBarThemeData(backgroundColor: ..., ...),
dialogTheme: DialogThemeData(backgroundColor: ..., ...),
```

## 三、间距体系

### 3.1 间距 Token

定义在 `ThemeSpacing`（`lib/theme/theme_spacing.dart`），自适应屏幕尺寸计算。

| Token | 默认值 | 适用场景 |
|-------|--------|----------|
| `formItemSpacing` | 8~16 | 表单相邻项间距 |
| `formGroupSpacing` | 16~32 | 表单组间距 |
| `formPadding` | 16~32 | 表单整体外间距 |
| `formItemPadding` | h:12~24, v:8~16 | 表单项内间距 |
| `formGroupPadding` | h:8~16, v:8~16 | 表单组内间距 |
| `contentPadding` | h:16~32, v:16~24 | 内容区域外间距 |
| `listPadding` | 12~24 | 列表整体外间距 |
| `listItemMargin` | 12~24 | 列表项间距 |
| `listItemPadding` | 12~16 | 列表项内间距 |
| `listItemSpacing` | 8~12 | 列表项内容间距 |
| `pagePadding` | 16~32 | 页面整体外间距 |

### 3.2 间距替换原则

```dart
// ❌ 禁止：硬编码固定值
EdgeInsets.all(16)
EdgeInsets.fromLTRB(16, 8, 16, 16)
const SizedBox(height: 16)

// ✅ 正确：使用主题间距
theme = Theme.of(context);
spacing = theme.spacing;
SizedBox(height: spacing.formItemSpacing)
Padding(padding: spacing.contentPadding)
```

### 3.3 元素间距规范

| 元素关系 | 间距值 |
|----------|--------|
| 相邻表单字段 | `formItemSpacing` |
| 表单分区 | `formGroupSpacing` |
| 卡片边缘到内容 | `contentPadding` |
| 列表项之间 | `listItemMargin` |
| 列表项标题与详情 | `listItemSpacing` |
| 图标与文字 | `SizedBox(width: 8)`（固定） |

## 四、组件库

### 4.1 通用组件清单

组件位于 `lib/widgets/common/`，**新增页面前必须先查阅该目录**，避免重复实现。

**导航与容器**

| 组件 | 说明 |
|------|------|
| `CommonAppBar` | 通用导航栏，自动处理返回按钮和平台适配 |
| `CommonCardContainer` | 通用卡片容器，圆角+主题色边框，可点击 |
| `CommonBottomSheet` | 通用底部弹窗 |
| `CommonDialog` | 通用弹窗 |
| `SelectionSheetShell` | 底部选择面板外壳（拖拽手柄+标题+内容槽），仅提供 chrome，不含选择逻辑 |

**操作与输入**

| 组件 | 说明 |
|------|------|
| `CommonAddButton` | 通用新增按钮（FAB）。不传 `label` 为圆形，传入为扩展样式 |
| `CommonSearchField` | 搜索输入框，支持展开动画与清除按钮 |
| `CommonTextFormField` | 通用表单输入框 |
| `CommonSelectFormField` | 通用表单选择项（点击弹出选择器） |
| `CommonUserPicker` | 用户单选面板（`showPicker` 返回单个值） |
| `MultiSelectSheet` | 多选面板（`show` 返回 `List<String>`） |
| `CommonIconPicker` | 图标选择器 |
| `CommonAttachmentField` | 附件字段 |
| `SelectionTrigger` | 选择器触发入口 |

**展示**

| 组件 | 说明 |
|------|------|
| `CommonGridFeatureItem` | 功能网格项（图标+文字），用于工具宫格 |
| `CommonSettingTile` | 设置列表项（图标+文字+箭头+分隔线） |
| `CommonEmptyView` / `EmptyDataView` | 空状态视图 |
| `CommonLoadingView` | 加载中视图 |
| `CommonBadge` / `SharedBadge` | 徽章 |
| `CommonTag` | 标签 |
| `CommonSectionHeader` | 分区标题 |
| `CommonSegmentedButton` | 分段按钮 |
| `CommonImagePreview` | 图片预览 |
| `UserAvatar` | 用户头像 |
| `ProgressIndicatorBar` | 进度条 |
| `ItemRelationPanel` | 账目关联面板 |
| `TreeSelect` / `TreeSelectFormField` / `TreeManageWidget` | 树形选择与管理 |
| `CommonDataListPage` / `CommonSimpleCrudList` | 列表页脚手架 |
| `SyncDataButton` | 同步按钮 |
| `RestartWidget` | 重启包装（语言/主题切换） |


### 4.2 卡片组件规范

**CommonCardContainer 配置：**

```dart
CommonCardContainer(
  padding: spacing.contentPadding,  // 内间距
  margin: EdgeInsets.only(bottom: spacing.formItemSpacing),  // 下间距
  onTap: () {},  // 可选，提供则支持 InkWell 水波纹
  child: ...,  // 内容
)
```

样式：
- elevation: 0（无阴影）
- color: `colorScheme.surface`
- borderRadius: 12
- border: `colorScheme.outline.withAlpha(46)` 宽度 1

### 4.3 功能网格项规范

**CommonGridFeatureItem 配置：**

```dart
CommonGridFeatureItem(
  icon: Icons.xxx,
  label: '名称',
  onTap: () {},
  isHighlighted: false,  // 高亮模式使用更强的透明度
)
```

样式：
- icon container: 40x40, borderRadius 8
- normal background: `primary.withAlpha(10)`
- highlighted background: `primary.withAlpha(15)`
- label: `theme.textTheme.labelMedium`（基准 12），字重 medium
- 整体边框 0.5px outlineVariant

### 4.4 设置列表项规范

**CommonSettingTile 配置：**

```dart
CommonSettingTile(
  icon: Icons.xxx,
  label: '设置名称',
  onTap: () {},
  isLast: false,  // 控制分隔线显示
)
```

样式：
- icon container: 40x40, borderRadius 20（圆形）
- background: `primary.withAlpha(20)`
- trailing: chevron_right icon
- 分隔线：缩进 68px，`outlineVariant.withAlpha(128)` 高度 1

## 五、字体排版规范

### 5.1 字号体系

字号定义在 `ThemeProvider._getTextTheme()`，**所有字号乘以用户的字体缩放系数 `fontSize`**（4 档：0.85 / 1.0 / 1.15 / 1.3）。

| Role | 基准字号 | 适用场景 |
|------|---------|----------|
| `displayLarge` | 96 | 超大数字展示 |
| `displayMedium` | 60 | 大数字（如活动累计次数） |
| `displaySmall` | 48 | — |
| `headlineLarge` | 40 | — |
| `headlineMedium` | 34 | — |
| `headlineSmall` | 24 | 页面内主标题 |
| `titleLarge` | 20 | 卡片主标题、导航栏标题 |
| `titleMedium` | 16 | 分区标题 |
| `titleSmall` | 14 | 次级标题 |
| `bodyLarge` | 16 | 正文（移动端最小正文字号） |
| `bodyMedium` | 14 | 列表项正文（默认） |
| `bodySmall` | 12 | 辅助说明、次要信息 |
| `labelLarge` | 14 | 按钮文字 |
| `labelMedium` | 12 | 小标签 |
| `labelSmall` | 10 | 徽章、极小标注 |

### 5.2 使用规则

```dart
// ✅ 正确：使用主题文本样式，自动适配字体缩放
Text('标题', style: theme.textTheme.titleMedium)
Text('说明', style: theme.textTheme.bodySmall?.copyWith(
  color: colorScheme.onSurfaceVariant,
))

// ❌ 禁止：硬编码 fontSize，绕过用户字体缩放设置
Text('标题', style: const TextStyle(fontSize: 16))
Text('徽章', style: TextStyle(fontSize: 10))
```

**关键约束：`copyWith` 时不要传入 `fontSize`**，否则同样绕过缩放。需要强调层级时用 `fontWeight`、颜色或 `letterSpacing`。

```dart
// ✅ 用字重和颜色表达层级
theme.textTheme.labelSmall?.copyWith(
  color: bgColor,
  fontWeight: FontWeight.w700,
)

// ❌ 用字号覆盖表达层级
theme.textTheme.labelSmall?.copyWith(fontSize: 10)
```

### 5.3 字重层级

| 用途 | 字重 |
|------|------|
| 主标题、强调数字 | `FontWeight.w700` / `w800` |
| 次级标题、选中态 | `FontWeight.w600` |
| 按钮文字、标签 | `FontWeight.w500` |
| 正文 | `FontWeight.normal` (400) |

## 六、图标规范

### 6.1 尺寸

| 场景 | 尺寸 |
|------|------|
| 行内图标（跟文字同行） | 14~16 |
| 列表项前置图标 | 18~20 |
| 按钮图标、导航图标 | 20~24 |
| 空状态大图标 | 36~64 |

图标与文字的间距固定 `SizedBox(width: 8)`（见 3.3）。

### 6.2 使用规则

- 统一使用 `Icons.xxx` 中的 **Material 图标**，不混入其他图标库
- 线性与填充成对使用：未选中态用 `_outlined`，选中态用填充版
  ```dart
  NavigationDestination(icon: Icon(Icons.xxx_outlined), selectedIcon: Icon(Icons.xxx))
  ```
- 同一层级只用一种风格（不要在同一列表里混用线性与填充）
- **纯图标按钮必须提供 `tooltip` 或语义标签**（可访问性要求）
  ```dart
  IconButton(
    icon: const Icon(Icons.add_rounded),
    tooltip: L10nManager.l10n.addNew(L10nManager.l10n.note),
    onPressed: () {},
  )
  ```

## 七、动效规范

### 7.1 时长

| 场景 | 时长 |
|------|------|
| 按压反馈、颜色/透明度变化 | 150~200ms |
| 展开/收起、面板出现 | 200~250ms |
| 弹窗、页面过渡 | 250ms |
| 强调动画（如打卡弹跳） | ≤500ms |

### 7.2 曲线

| 场景 | 曲线 |
|------|------|
| 元素进入 | `Curves.easeOut` / `easeOutCubic` |
| 元素退出 | `Curves.easeIn` |
| 尺寸/位置变化 | `Curves.easeInOut` |

页面过渡统一使用 `Offset(0.15, 0)` → `Offset.zero` 的 `SlideTransition`（见 12.1）。

### 7.3 性能与克制

- **只动画 `transform` 与 `opacity`**，避免动画 `width`/`height`/`top`/`left`（触发重排）
- 单屏同时动画的元素不超过 1~2 个
- 动画不得阻塞用户输入
- 尊重系统"减弱动态效果"设置

### 7.4 反馈时机

| 事件 | 要求 |
|------|------|
| 按下 | 100ms 内给出视觉反馈（水波纹 / 缩放 / 颜色变化） |
| 操作成功 | 给出确认反馈（SnackBar / 勾选 / 数值跳动） |
| 操作失败 | 明确说明原因，**禁止静默失败** |
| 异步操作 >300ms | 显示加载指示器 |

## 八、触摸与反馈规范

### 8.1 触摸目标

- 最小触摸区域 **44×44dp**（Material 为 48×48dp）
- 视觉尺寸小于 44dp 时，必须扩大热区：
  ```dart
  IconButton(  // IconButton 默认热区 48x48，可直接使用
    icon: const Icon(Icons.close, size: 18),
    onPressed: () {},
  )
  // 或用 Container + alignment 撑开热区
  GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {},
    child: Container(width: 44, height: 44, alignment: Alignment.center,
      child: const Icon(Icons.close, size: 16)),
  )
  ```
- 相邻可点击元素间距 ≥ 8dp

### 8.2 手势可发现性

- **禁止使用无视觉提示的隐藏手势**（长按、双击、滑动）作为**主要操作入口**
- 手势只能作为**快捷方式**，同时必须提供可见入口
- 高频操作使用最易触发的手势（点击），低频操作可放入溢出菜单
- 破坏性操作（删除）需要二次确认或提供撤销

### 8.3 反馈要求

| 场景 | 要求 |
|------|------|
| 点击 | 水波纹或缩放反馈 |
| 重要操作（打卡、提交） | 触感反馈 `HapticFeedback` |
| 操作成功 | SnackBar 或界面状态变化 |
| 达到限制 / 操作被拒绝 | **必须给出可见提示**，不能只给触感或静默 |
| 误操作 | 提供撤销入口 |

## 九、状态规范

| 状态 | 表达 |
|------|------|
| 加载中 | `CommonLoadingView` 居中，或列表骨架屏 |
| 空数据 | `CommonEmptyView`：图标 + 说明文案 + 可选操作按钮 |
| 错误 | 说明原因 + 恢复路径（重试按钮） |
| 禁用 | 降低不透明度（0.38~0.5），且不可响应点击 |
| 只读 | 视觉上区别于禁用：正常不透明度 + 锁图标或说明文字 |
| 达到上限 | 明确的文字说明 + 视觉标记（如"今日已满"徽章） |

**空状态必须有行动指引**，不能只显示"暂无数据"：

```dart
CommonEmptyView(
  icon: Icons.emoji_events_outlined,
  message: L10nManager.l10n.noActivityDefinitions,
  actionLabel: L10nManager.l10n.createFirstActivity,
  onAction: _navigateToCreate,
)
```

## 十、可访问性规范

| 要求 | 标准 |
|------|------|
| 正文文字对比度 | ≥ 4.5:1 |
| 大号文字（≥18px 粗体 / ≥24px） | ≥ 3:1 |
| 图标对比度 | ≥ 3:1 |
| 纯图标按钮 | 必须有 `tooltip` 或 `Semantics` 标签 |
| 颜色表意 | 不能只靠颜色传达信息，需配合图标或文字 |
| 字体缩放 | 所有文字使用 `theme.textTheme`，支持 0.85~1.3 倍缩放 |
| 点击目标 | ≥ 44×44dp |

**颜色不能单独表意**（色盲友好）：

```dart
// ❌ 只用颜色区分"已达上限"
Text('今日', style: TextStyle(color: Colors.orange))

// ✅ 颜色 + 图标 + 文字
Row(children: [
  Icon(Icons.check_circle, size: 14, color: Colors.orange),
  Text('今日已满', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w700)),
])
```

## 十一、反模式清单

以下是本项目已出现过或易出现的问题，开发时必须避免：

| 反模式 | 问题 | 正确做法 |
|--------|------|----------|
| **手势与频次倒置** | 高频操作用长按，低频操作用点击，用户找不到主功能 | 高频操作 = 点击；低频操作放可见入口或溢出菜单 |
| **隐藏手势无提示** | 长按/滑动无任何视觉线索 | 提供可见入口，手势仅作快捷方式 |
| **硬编码 fontSize** | 绕过用户字体缩放设置，大字体模式下不可读 | 使用 `theme.textTheme.xxx`，用字重/颜色表达层级 |
| **硬编码间距/颜色** | 多端不一致，暗色模式失效 | 使用 `theme.spacing` / `colorScheme` |
| **静默失败** | 操作被拒绝无任何提示，用户以为卡死 | 给出 SnackBar 或可见状态说明 |
| **丢弃操作结果** | `provider.checkIn()` 返回 `bool` 却不检查 | 检查返回值并给出对应反馈 |
| **颜色单独表意** | 色盲用户无法区分 | 颜色 + 图标 + 文字三重表达 |
| **无撤销的破坏性操作** | 误删无法恢复 | 二次确认或提供撤销 |
| **导航到详情用点击、主操作用长按** | 优先级倒置 | 见第一行 |
| **组件内重复实现已有 UI 模式** | 维护成本高、风格不一致 | 先查 `lib/widgets/common/`，确实没有才新建 |

## 十二、页面规范

### 12.1 页面过渡动画

所有页面使用统一的 SlideTransition：

```dart
SlideTransition(
  position: Tween<Offset>(
    begin: const Offset(0.15, 0),
    end: Offset.zero,
  ).animate(CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
  )),
  child: child,
)
```

- 过渡时长：250ms
- 曲线：easeOutCubic（缓出）

### 12.2 NavigationBar 规范

底部导航栏使用 M3 NavigationBar：

```dart
NavigationBar(
  elevation: 0,
  height: 72,
  backgroundColor: colorScheme.surface,
  indicatorColor: colorScheme.secondaryContainer,
  destinations: [
    NavigationDestination(icon: Icons.xxx_outlined, selectedIcon: Icons.xxx, label: ''),
  ],
)
```

- 中间添加按钮（FAB）使用 AnimatedContainer + AnimatedRotation 实现展开/收起动效
- 遮罩层使用 `colorScheme.scrim.withAlpha(31)`

### 12.3 列表页规范

| 元素 | 规范 |
|------|------|
| 列表外层间距 | `spacing.listPadding` 或 `spacing.contentPadding` |
| 列表项间距 | `spacing.listItemMargin` |
| 列表项内间距 | `spacing.listItemPadding` |
| 列表项圆角 | `ThemeRadius` 值 |
| 加载状态 | `CommonLoadingView` 居中显示 |
| 空状态 | `CommonEmptyView` 居中显示，message 参数配置文案 |
| 刷新 | `CustomRefreshIndicator`（NotesTab 场景）或自动刷新 |

### 12.4 表单页规范

| 元素 | 规范 |
|------|------|
| 表单外间距 | `spacing.formPadding` |
| 表单项间距 | `spacing.formItemSpacing` |
| 表单组间距 | `spacing.formGroupSpacing` |
| 表单项内间距 | `spacing.formItemPadding` |
| 按钮高度 | 48（主要操作），44（次要操作） |
| 输入框 | `OutlineInputBorder`，圆角适配 `ThemeRadius` |

## 十三、开发原则

### 13.1 新页面开发 Checklist

- [ ] 使用 `CommonAppBar` 构建导航栏
- [ ] 从 `Theme.of(context).spacing` 获取间距，无硬编码 EdgeInsets
- [ ] 颜色全部使用 `colorScheme` 系列
- [ ] 暗色/亮色主题均测试通过
- [ ] 字体使用 `theme.textTheme.xxx`，**不传入 `fontSize`**（可缩放，见第五章）
- [ ] 图标尺寸符合第六章规范；纯图标按钮提供 `tooltip`
- [ ] 点击目标 ≥ 44×44dp（见 8.1）
- [ ] 高频操作用点击触发，无隐藏手势作为主入口（见 8.2）
- [ ] 所有操作有明确反馈，无静默失败（见 8.3 / 11）
- [ ] 卡片使用 `CommonCardContainer` 或基于其扩展
- [ ] 加载/空状态使用 `CommonLoadingView` / `CommonEmptyView`
- [ ] 路由过渡使用统一动画
- [ ] `flutter analyze` 无错误

### 13.2 禁止事项

1. **禁止硬编码间距** —— 始终使用 `theme.spacing`
2. **禁止硬编码颜色** —— 始终使用 `theme.colorScheme`
3. **禁止硬编码 `fontSize`** —— 使用 `theme.textTheme` + 字重/颜色表达层级
4. **禁止使用 `withOpacity()`** —— 使用 `withAlpha()` 或 `withValues(alpha:)`
5. **禁止新建冗余组件** —— 先检查组件库是否存在
6. **禁止在页面内构建重复 UI 模式** —— 提取为组件
7. **禁止隐藏手势作为主要操作入口** —— 必须提供可见入口
8. **禁止静默失败** —— 操作被拒绝时给出可见提示

> 完整反模式清单及成因见第十一章。

### 13.3 组件贡献规范

新增通用组件需满足：
1. 放在 `lib/widgets/common/` 目录
2. 使用 Material 3 主题系统，不硬编码颜色/间距
3. 支持亮色/暗色主题
4. 必须 export 或在该目录下新增文件
5. 单文件原则（组件+样式，不超过 200 行）

## 十四、文件结构

```
lib/
├── theme/
│   ├── theme_spacing.dart          # 间距 Token 定义
│   └── theme_radius.dart           # 圆角 Token 定义
├── widgets/
│   └── common/
│       ├── common_app_bar.dart       # 通用导航栏
│       ├── common_card_container.dart # 通用卡片容器
│       ├── common_grid_feature_item.dart # 功能网格项
│       ├── common_setting_tile.dart  # 设置列表项
│       ├── common_empty_view.dart    # 空状态
│       ├── common_loading_view.dart  # 加载状态
│       └── ...                       # 其他通用组件
├── providers/
│   └── theme_provider.dart          # 主题状态管理
└── pages/                           # 各页面引用 theme.spacing
```

## 十五、参考

- Material Design 3 规范：https://m3.material.io/
- Flutter ThemeData 文档：https://api.flutter.dev/flutter/material/ThemeData-class.html
- ColorScheme 色板生成：https://api.flutter.dev/flutter/material/ColorScheme/fromSeed.html
