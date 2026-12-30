# Changelog

All notable changes to this project will be documented in this file.

## [1.5.6] - 2026-12-30

### Bug Fixes

- Fixed refund amounts being double-counted in the balance of "All time", "Last day", and daily statistics
- Fixed yearly book real-time cash balance not matching the statistics balance; debt/transfer entries are no longer included in the real-time balance
- Fixed the wrong sign of the entry generated when creating a "lend" debt (lend amounts should be negative), with automatic repair of existing wrong historical data
- Fixed cross-year debts not being able to record repayments/collections in yearly books (debt-related entries are no longer restricted by the book's year)
- Fixed related entries remaining after deleting a debt, with automatic cleanup of historical orphaned entries
- Fixed editing a debt's amount/date/fund not updating the corresponding entry
- Fixed abnormal sign display for negative transfer amounts in timeline entry cards

## [1.5.5] - 2026-12-30

### Features

- New account book types: create yearly books or normal books; yearly books can set a calendar year and opening/closing cash balances
- Yearly books only accept entries within their calendar year, and recurring entries outside the year are skipped when auto-generated
- Existing books can set their book type and year once when edited; the setting is locked afterwards
- Show the real-time cash balance of yearly books on the book list, book edit page, and the statistics page title bar
- New "Exclude from Income & Expense" switch on entries: excluded entries do not count toward statistics, monthly reports, or the real-time cash balance
- Excluded entries are marked in the entry list and entry cards

## [1.5.4] - 2026-09-15

### Features

- New "Activity Check-in" component on the records page: shows this month's check-in count for up to 3 activities, tap to check in
- Choose which activities the component displays in UI settings, and reorder or toggle it like other components
- Improved check-in interaction: tap the card to open the check-in sheet (was long-press); a detail entry is now shown in the card's top-right corner
- New shared add-button component; the add entries in the note list and record list are now visually consistent
- Hint text added to the note title input

### Bug Fixes

- Fix no feedback when an activity reached its daily limit; check-in success and limit-reached are now both announced
- Fix newly added display components not being back-filled into existing users' UI settings

## [1.5.3] - 2026-09-07

### Features

- Notes are now global data, no longer tied to account books; queries no longer filter by book
- Note groups are globalized: loaded from all books, groups with the same display name are merged transparently
- Support manual debt clearing

### Bug Fixes

- Fix account list filter conditions not taking effect after deletion (only clearing worked)
- Fix missing add entry in note list page

## [1.5.1] - 2026-08-26

### Features

- Attachment lazy loading: first sync no longer downloads all attachments, only metadata; files are downloaded on demand from the server
- Undownloaded attachments in the attachment list show a cloud icon; tap to download locally and open

### Bug Fixes

- Fixed sync not triggering historical backfill after receiving a new data share (re-sync once to apply)
- Fixed attachment list only showing own attachments while other book members' attachments were missing
- Fixed sync deserialization crash caused by server delete logs

## [1.5.0] - 2026-08-25

### Features

- Period module now supports data sharing: share period data with other users for read-only viewing
- Added period module toggle in share settings page
- Period calendar page AppBar now has a user selector dropdown to switch between own and shared period data
- Shared data displays SharedBadge with source indicator and automatically enters read-only mode
- Sync pull supports backfill: automatically fetches sharer's historical data when a share relationship is established

### Improvements

- Fixed sync pull data isolation: added missing visibility rules for userShare-based shared data
- Materialized userShare logs into rel_user_share table on the backend for efficient querying

## [1.2.2] - 2026-08-20

### Features

- Add new "Tools" bottom tab with a feature hub: book data (accounts, categories, merchants, accounts, tags, projects, debts, fixed income/expense, bookkeeping rules), lifestyle extensions, and data tools (books, import, attachments, reports, sync)
- Split notes and reports into standalone feature pages with their own list providers
- Slimmed-down Mine tab for a minimal personal center
- Add Font Awesome icon support

### Improvements

- Unified feature hub layout: grouped sections, consistent card styling, lighter visuals

## [1.2.1] - 2026-08-19

### Features

- Add period record module with a cycle + daily-detail two-layer model: one-tap start/end replaces manual daily logging, historical backfill, and cycle batch delete
- Period prediction: calendar rendering, prediction statistics, and cross-month prediction display
- Onboarding guide to configure the typical period length
- Add period status toggle in app settings

### Improvements

- Optimized period pages: compact hero card, 2x2 statistics tiles, bottom-sheet day interactions
- Simplified historical backfill with date pickers instead of a two-step flow
- Month switching reuses cached statistics to avoid full-table queries

### Fixes

- Historical backfill cycles in earlier months not being found
- Delete button not responding after the period has ended
- End-period now requires confirmation

## [1.2.0] - 2026-08-16

### Features

- Admin data isolation: removed books are hidden locally with sync paused (isRemoved flag), local data kept; re-join restores the book and syncs incrementally
- Handle self bookMember join/leave events: first join pulls full history, removal hides the book and pauses sync
- bookMember delete log carries userId/accountBookId to notify removed members
- Smart score-based sorting for dropdown select fields (category/shop/tag)

### Improvements

- iOS build compatibility: adapt to Xcode 26.3 with DKPhotoGallery xcassets, Podfile post_install resource cleanup

### Fixes

- Sync: account book not persisted when create log lacks isRemoved field

## [1.1.14] - 2026-07-12

### Features

- Paginated sync pull/push: migrate data option on reset auth page
- Sync API supports businessTypes filter for priority sync
- Sync priority optimization with batch transaction support

### Enhancements

- Timeline/calendar view redesign: fix overflow, simplify layout

### Fixes

- Dashboard income/expense stats affected by sibling pages
- DatabaseDebug release mode guard with dead code cleanup
- Reuse existing AppDatabase to avoid drift multi-db warning

## [1.1.13] - 2026-07-02

### Features
- Rule tag action supports append/replace mode: ToggleButtons switch, two-row action layout
- Tree select: recent-use sort, always-visible search bar, recent view toggle
- Smart recommend view + tree select sheet refactor

### Fixes
- Resolve tag names after rule engine sets tags
- Pass append flag to executor, fix layout overflow
- Persist rule-applied tag changes on edit page

## [1.1.12] - 2026-07-01

### Features
- Tag multi-select: ItemRelField table, backward-compatible with single-tag logs, rule engine adaptation, multi-select chip UI in list/form/filter

### Enhancements
- Category/shop `is_bookkeeping_selectable` toggle: edit dialog switch to control availability in bookkeeping form
- Category/shop batch move: provider batch state + tree selector + UI flow
- Mine tab grid changed to 4 columns with alignment
- Non-selectable items show lock icon only (no grey/italic)

## [1.1.11] - 2026-06-28

### Features
- Large transaction analysis: monthly large txn count/totals, month-over-month comparison, narrative section with txn list

### Improvements
- Report narrative styling: primary-colored category names, bold-red amounts, bold-green percentages
- Unified tree select search-create entry across all paths via TreeSelectSheet

### Fixes
- Category/shop sort order fixes: sortOrder defaults to 1, sorted by recent usage, null-safety in fromCreateLog

## [1.1.10] - 2026-06-28

### Features
- Bookkeeping rules: condition editor (field/comparator/value dynamic linking) + action value picker, AND/OR nested groups, semantic summaries, auto-generated rule name
- Category/merchant tree management: hierarchical display, expand/collapse, batch CRUD
- TreeSelectFormField: search, expand/collapse, cascade multi-select, check animation
- CommonSelectFormField category "More" panel uses new tree component
- Recurring (auto bookkeeping) module
- Report narrative layer: executive summary, section insights, recommendations

### Improvements
- TreeSelectFormField redesigned with level-colored bookmark tabs + 26px indentation
- CommonSelectFormField and TreeSelectFormField share SelectionTrigger/SelectionSheetShell components
- Toast redesign, list/detail UI redesign, tab order adjusted

### Fixes
- Fixed double indentation and expand arrow overlap in tree items
- Fixed action value callback missing setState
- Fixed rule name overflow, duplicate AND/OR in nested groups
- Fixed category/shop Provider lazy init null pointer

## [1.1.9] - 2026-06-21

### Features
- Monthly report: monthly income/expense statistics based on filtered notes, with year/month switching and charts
- Notes tab redesign: added Notes/Reports tab switch, unified filter conditions
- Report tile supports swipe-to-delete

### Optimizations
- Report strings migrated to ARB for complete i18n support
- Report filter integrated into note filter panel for unified filtering experience

## [1.1.8] - 2026-06-17

### Features
- Activity record now supports editing remark/location/time
- Item create form supports selecting target account book

### Bug Fixes
- Activity record sync replay missing update branch caused remote data deletion
- Activity record local update had no DB effect (missing update in executeLog)
- Modern item form _sectionVisible list index out of range

### Optimizations
- Book selector redesigned: M3 bottom sheet style with search filter
- Shared badge simplified: icon removed, subtle background with username only
- Activity detail: username moved to right, shared records shown with opacity + lock icon
- Removed duplicate activity name from navigation bar
- Unified update method, removed single-field updateActivityRecordTime

## [1.1.7] - 2026-06-16

### Features
- Quick-create account items from fuel form: pre-fill amount/date/description, inherit category/merchant/tags from last linked record
- Redesign filter sheet: dynamic condition cards, type switching, visual operation

### Optimizations
- Fuel link-panel defaults to current book, shorter title, removed close button
- Fuel list fuel grade no longer italic
- Fix common search field crash on hot restart

## [1.1.6] - 2026-06-13

### Features
- Member cards now display real user avatars with photo fallback
- Replace invite code dialog with CommonUserPicker (search + avatars)
- Fund list cards now have edit entry point

### Optimizations
- Redesign server config page: compact header, unified form card with mode toggle, AnimatedSwitcher
- Redesign reset auth page: card-based form layout matching server config
- Redesign bottom navigation bar: rounded indicator, center FAB glow shadow, smoother expand animation
- Redesign book list page: Material+InkWell cards, MetaBadge widget, consistent spacing
- Redesign book form page: permission grid table, simplified permission labels
- Redesign fund form page: compact card layout, themed spacing overrides
- Optimize CommonDataListPage: skeleton loading, empty state with CTA, error retry, pull-to-refresh
- Server URL field: link/link-off status icons with three-state color coding
- Hide back button on first-launch guided setup

### Bug Fixes
- Fix crash when disposed UserProvider is accessed after sync completion
- Fix navigation error using '/' instead of '/home' route name
- Fix crash after credential reset due to disposed provider access

## [1.1.5] - 2026-06-11

### Features
- Add remark field to check-in records, enter notes when checking in
- Display creator avatar and username in detail page records
- Add 💩 emoji to activity definition picker

### Optimizations
- Cards show total check-in count instead of today count, per-user daily limit tracking
- Redesigned record rows: two-line layout with datetime + user + remark
- Activity definition changes now auto-trigger data sync

### Style
- Activity page upgraded to claymorphism: larger border-radius, multi-layer shadows, progress indicators

## [1.1.4] - 2026-06-10

### Features
- Data permission: user-to-user module-level sharing (supports debt, vehicle, fuel records)
- Activity module moved out of ledger scope, now controlled by data sharing permissions
- Activity toggle added to data sharing settings page
- Activity icon moved to Data Tools section on Me tab

### Optimizations
- Removed dedicated activity statistics API, unified with list query + client-side aggregation

### Bug Fixes
- Fixed debt sync bugs: DeleteLog missing debt case, createDebt transaction, loadMore concurrency
- Fixed sync errors being silently ignored, ensuring sync exceptions are properly reported

## [1.1.3] - 2026-06-07

### Features
- Added activity check-in module: prefabricated activity list, daily tap to increment count
- Activity check-in page, activity definition editor, check-in entry on Me tab
- Drag-to-reorder for statistics components on Items tab (configured in Settings)

### UI Enhancements
- Recent checkins now grouped by activity with emoji and count badges
- Activity statistics card standalone with "Activity Statistics" title
- Statistics tab time range selector supports "All" range, activity stats adapts to all periods

### Bug Fixes
- Fixed activity statistics not loading when "All" time range selected
- Fixed activity statistics title not using internationalization

## [1.1.2] - 2026-06-07

### Features
- Added generic item relation module (ItemRelationPanel) with display, replace, and swipe-to-dismiss
- Fuel record detail page now shows linked account card, tappable to item edit
- Redesigned fuel record form relation area with "Add"/"Replace" header pattern and swipe-to-dismiss
- Redesigned multi-select indicator to corner check icon style
- Added inline "Create Item" in relation search dialog with auto-select after creation

### UI Enhancements
- Redesigned fuel record form with compact formula row: `price × volume = total`
- Added gradient accent bars to relation cards, matching item list page style
- Note form relation cards now navigate to item detail on tap
- Removed "Quick Add" button from fuel record detail page

## [1.1.1] - 2026-06-03

### UI Enhancements
- Redesigned book create/edit page with magazine-style card layout, hero icon area, inline currency selector
- Redesigned book list page with CommonCardContainer cards
- Redesigned user info page with hero avatar and staggered fade-in animation
- Redesigned selector list as ModalBottomSheet with colored dot indicators
- Redesigned member permission area with compact horizontal pill toggles, removed double borders
- Enhanced CommonBadge pill layout, added suffix and readOnly to CommonTextFormField

### Bug Fixes
- Fixed keyboard not dismissing when switching tabs
- Fixed currency bottom sheet overflow on small screens
- Fixed TextEditingController disposed during dialog dismiss animation (crash)
- Added confirmation dialog for member removal (i18n support)

## [1.1.0] - 2026-05-31

### UI Enhancements
- Major UI upgrade — Material 3 theme system, spacing tokens, page transitions, component extraction
- Redesigned mine tab page layout with modern card-based design
- Redesigned item add/edit forms with section-based layout (amount, category, account & tags, notes)
- Redesigned calendar mode with compact inline income/expense chips and stylized date badges
- Redesigned item list, timeline, advance tiles and containers with cleaner visuals
- Redesigned notes tab with pill-chip group filter and bottom sheet for many tags
- Redesigned category statistics components with Material 3 color palette and card wrapper
- Redesigned category tab selector with pill-style segmented control
- Redesigned daily statistic bar and calendar widgets
- Applied consistent card containers across statistics widgets
- Fixed invisible tab text in light/dark themes
- Fixed gift card list page tab text color in light theme
- Replaced hardcoded EdgeInsets with theme.spacing across all remaining pages

### Bug Fixes
- Fixed income type not included in category statistics query (SQL three-valued logic)
- Fixed large number truncation in book statistic card with FittedBox auto-scaling
- Fixed fromUpdateLog missing fields for note groupCode, debt dates, fund lastAccountItemAt
- Fixed fuel record issues — list refresh, decimal places, focus-based auto-calc, card tap navigation
- Added SyncCompletedEvent listener to reload note groups after sync

### Other
- Enable Claude HUD plugin support

## [1.0.13] - 2026-05-30

### New Features
- New fuel record module — manage vehicles (add/edit/delete) and track refuel records
- Refuel form with mileage, volume, unit price, total amount (auto-calculate any two), fuel grade, full tank/fuel light flags, station, and remarks
- Timeline-style list with dual-layer cards for key data, with edit and delete support
- Fuel consumption statistics page showing average consumption, total cost, total mileage
- Vehicle selection persisted to local config, auto-restored on next visit
- Fuel record detail supports one-tap bookkeeping entry

## [1.0.12] - 2026-05-15

### New Features
- New activity record module: record daily activities with name, location, and time
- Notes tab integrates notes & activity records, switched via TabBar
- Activity statistics moved to Statistics tab, linked with time range selector
- Added activity statistics toggle in UI Layout Settings
- Activity records support log-driven sync
- Internationalization (EN/ZH/Hant)

## [1.0.11-alpha.1] - 2026-04-28

### Bug Fixes
- Fixed statistics page week range calculation
- Fixed accounting page statistics not loading on first visit


## [1.0.10] - 2026-04-22

### New Features
- Statistics page: added project statistics list with tap-to-navigate
- Settings: added display toggles for statistics charts (book, project, category)

### Bug Fixes
- Fixed project selection not taking effect
- Decoupled accounting page monthly stats from statistics page


## [1.0.9] - 2026-04-18

### New Features
- Gift Card module
  - Gift card list page with "Received" and "Sent" tabs
  - Gift card detail page with status display and action buttons (Send/Receive/Mark as Used/Void/Extend)
  - Gift card form page for creating and editing
  - Support for selecting recipients from book members or by invite code
  - Expiration time support with permanent validity option
  - Gift card status workflow: draft → sent → received → used/expired/voided
  - Icon selection for gift cards with CommonIconPicker component
  - Internationalization support (English, Simplified Chinese, Traditional Chinese)


## [1.0.7] - 2025-09-22

### New Features
- Add user monthly statistics chart


## [1.0.6] - 2025-09-06

### Feature Enhancements
- Enhanced daily statistics bar chart interaction
  - Added full date information display when clicking on chart columns
  - Improved tooltip formatting with formatted amounts and income/expense type labels
- Implemented credential refresh option in sync settings for token renewal without data loss

## [1.0.5-beta.1] - 2025-09-02

### New Features
- Add webRTC video chat

## [1.0.4-alpha.2] - 2025-08-27

### Bug Fixes
- Bottom bar center “+” button: prevent taps on surrounding area from triggering expand/add; only the inner circular button responds

## [1.0.4-alpha.1] - 2025-08-27

### Feature Enhancements
- Daily statistics (Calendar) rebuilt with Syncfusion SfCalendar
  - Localized month/week labels; only current-month days shown
  - New income/expense multi-select toggles; calendar cells render amounts per selection
  - Visual polish: tighter cells, theme-adaptive colors, hidden overflow menu
- Items calendar switched to SfCalendar with markers; improved selection style and no build-phase setState
- Daily bar chart consolidated as `DailyStatisticBar` (unified card + chart)

### Tooling/Config
- Gradle 8.7, AGP 8.6.0, Kotlin 2.1.0; JDK 17 recommended
- l10n: removed deprecated synthetic-package option

## [1.0.3] - 2025-08-27

### Feature Enhancements
- Added UI Layout Configuration page with debt display toggle
  - New settings page accessible via "Mine" tab → "System Settings" → "UI Layout Settings"
  - Configurable debt information display in accounting page
- Added daily income/expense statistics feature
  - New daily statistics component (bar chart) with toggle between income and expense views
  - New daily statistics component (calendar view)
  - Configurable display options in UI settings
  - Integrated into accounting page with responsive chart visualization

## [1.0.2] - 2025-08-20

### Feature Enhancements
- New ItemsPage for displaying transactions by filter, using ItemsProvider for state management
- Route `AppRoutes.items` added, supports passing `BookMetaVO`, `ItemFilterDTO`, and optional `title`
- Statistics page category click now navigates to ItemsPage with category filter and the selected time range applied
- ItemsPage supports custom title (e.g., category name) and search; add button removed per design
- Category statistics card defaults to list view instead of pie chart
- Category, Fund, Merchant, Tag, and Project lists now support clicking an entry to navigate to ItemsPage with the corresponding filter applied
- CommonSimpleCrudList supports optional onItemTap callback for page-level navigation (kept generic; no business logic inside component)

### Bug Fixes
- Fixed initial flicker where statistics briefly showed an incorrect overall range before switching to monthly
- Ensured statistics load with a consistent initial time range (current month) and preserve the selected range

## [1.0.1] - 2025-08-12

### Feature Enhancements
- Add attachment_list_page to view attachments

## [1.0.0] - 2025-07-22

### Feature Enhancements
- Upgrade to v1.0.0
- Adapted to the latest Flutter version
- Optimized note group filter UI
- Fixed compatibility issues and improved overall stability

## [1.0.0-alpha.23] - 2024-07-20

### Feature Enhancements
- Statistics page: Only loads and displays data for the currently selected time range, avoiding duplicate/overlapping data loads
- Category statistics: Now displays the number of records (笔数) for each category in the list
- UI: Category pie chart and list are now merged into a single card with toggle switch for better user experience

### Bug Fixes
- Fixed issue where statistics page would briefly show monthly data then switch to all data
- Fixed duplicate data loading when switching books or time ranges

## [1.0.0-alpha.22] - 2025-07-14

### Feature Enhancements
- Statistics page: Time range selector refactored as an independent component, with improved Material 3 style and theme adaptation
- Statistics data now supports filtering by custom time range (all/year/month/week/custom)
- Optimized time range selector padding for a more compact layout

### Bug Fixes
- Calculator panel: Fixed bug where only the first operand could have a decimal, now both operands support decimals
- Calculator panel: Fixed floating-point precision issue when chaining operations (e.g., 1+2+3)

## [1.0.0-alpha.21] - 2025-07-13

### Feature Enhancements
- Enhanced note group filtering functionality
  - Added dynamic group filter component with multi-select support
  - Implemented automatic group list refresh when new groups are created
  - Added event-driven group list updates for real-time synchronization
  - Optimized group filter layout with wrap display for better space utilization

## [1.0.0-alpha.20] - 2025-07-02

### Feature Enhancements
- Added conditional rendering for tag badges with primary color styling

### Code Improvements
- Fixed syntax errors in conditional rendering logic
- Replaced deprecated `withOpacity` method calls with `withAlpha`
- Optimized layout structure for better maintainability
- Adjusted UI element order and spacing for improved visual hierarchy

## [1.0.0-alpha.19] - 2025-05-08

### Feature Enhancements
- Added a search bar to the `item_list_page` navigation bar, styled similarly to the `notes_tab`.
  - Integrated `CommonSearchField` for consistent design.
  - Enabled search functionality to filter items based on keywords.

### Code Improvements
- Refactored `item_list_page` to include search functionality and improve user experience.

## [1.0.0-alpha.18] - 2024-04-05

### Feature Enhancements
- Enhanced image preview functionality
  - Added semi-transparent background for better visual experience
  - Improved image preview controls and interactions
  - Enhanced error handling and loading states
  - Optimized image display performance

### Code Optimization
- Improved code structure and maintainability
  - Removed deprecated API usage
  - Enhanced error handling mechanisms
  - Optimized file operations

### Internationalization
- Added new translations for image preview actions
  - Save to gallery button text
  - Open with external app button text
  - Save success message
  - Error message handling

## [1.0.0-alpha.17] - 2024-04-04

### Feature Enhancements
- Enhanced QuillEditor image support
  - Added support for displaying uploaded images in QuillEditor
  - Integrated with attachment system for image handling
  - Improved image rendering and layout in editor
  - Enhanced user experience with visual feedback

## [1.0.0-alpha.16] - 2024-04-03

### Feature Enhancements
- Added attachment support for notes
  - Support uploading and managing multiple attachments in notes
  - Support viewing and deleting attachments
  - Support various file types including images and documents
  - Optimized attachment storage and retrieval mechanism

### Code Optimization
- Enhanced note attachment handling
  - Implemented efficient attachment state management
  - Added robust error handling for file operations
  - Improved attachment synchronization with backend
  - Optimized attachment upload and deletion process

### Enhancements
- Enhanced note editor functionality
  - Migrated note form state management to Provider pattern
  - Improved attachment handling with better error management
  - Optimized UI responsiveness and state updates

### Code Optimization
- Refactored note form page structure
  - Separated state management into dedicated provider
  - Enhanced code maintainability and reusability
  - Improved error handling and user feedback

## [1.0.0-alpha.15] - 2024-03-27

### Enhancements
- Enhanced data synchronization mechanism
  - Added automatic sync trigger for newly created transactions
  - Added automatic sync trigger for newly created notes
  - Added automatic sync trigger for newly created debts
  - Optimized sync state management to prevent duplicate syncs

### Bug Fixes
- Fixed sync service URL not taking effect immediately
  - Previously required app restart to apply changes
  - Now updates take effect as soon as the URL is modified

## [1.0.0-alpha.14] - 2024-03-20

### Enhancements
- Improved account type switching experience
  - Automatically convert amount to positive when switching from expense to income
  - Automatically convert amount to negative when switching from income to expense
  - Optimized amount conversion logic to maintain data consistency

## [1.0.0-alpha.13] - 2024-03-16

### Enhancements
- Optimized account display in transaction list
  - Display account name as a badge after category name
  - Limit account name to maximum 10 characters
  - Adjusted badge style with borders and lighter colors
  - Improved text alignment and spacing
- Enhanced attachment selection experience
  - Added image_picker for photo gallery selection
  - Optimized bottom menu style
  - Improved visual feedback following Material Design 3 guidelines

### Code Optimization
- Optimized ItemsContainer component layout structure
- Enhanced CommonAttachmentField component file selection functionality
- Improved code maintainability and reusability

## [1.0.0-alpha.12] - 2024-03-15

### Enhancements
- Improved attachment upload user experience
  - Fixed image selection issues on certain devices
  - Optimized file picker implementation
  - Enhanced file selection compatibility

### Code Optimization
- Enhanced CommonAttachmentField component implementation
  - Integrated image_picker for gallery selection
  - Utilized file_picker for file selection
  - Improved code maintainability

## [1.0.0-alpha.11] - 2025-03-12

### Bug Fixes
- Fixed transaction time resetting to 00:00 bug
- Fixed synchronization issue caused by null account type check

## [1.0.0-alpha.10] - 2025-03-11

### Code Refactoring
- Optimized data driver layer code structure
  - Reorganized LogDataDriver class methods by CRUD order (Create, Read, Update, Delete)
  - Grouped methods by business domain (User, Book, Transaction, Category, Merchant, Tag, Fund Account, Note, Debt)
  - Maintained consistent method order between LogDataDriver and BookDataDriver
  - Enhanced code readability and maintainability

## [1.0.0-alpha.9] - 2025-03-10

### Feature Enhancements
- Added refund functionality
  - Support refund operation for expense transactions
  - Automatically link refund records as income to original transactions
  - Optimized refund form with auto-filled original transaction information
  - Support modification of refund amount, account, and date

### UI Improvements
- Enhanced transaction edit page
  - Show refund button only for expense transactions
  - Improved form layout and interaction experience
- Optimized form components
  - Removed unnecessary Provider dependencies
  - Simplified component structure for better maintainability

### Code Quality Improvements
- Refactored RefundFormPage component
  - Removed nested components for simpler code structure
  - Optimized state management for better performance
  - Added error handling and user feedback
- Added event notification mechanism
  - Send event notifications after refund operations
  - Optimized data update process

### Framework Updates
- Upgraded Flutter to 3.29.1

## [1.0.0-alpha.8] - 2025-03-05

### Feature Optimization
- Refactored event handling system
  - Merged transaction/debt/note events into unified file
  - Added debt and transaction change event bus subscriptions
  - Improved event dispatch mechanism using database entity updates
  - Optimized event response process for better app responsiveness

- Enhanced UI component interaction
  - Optimized list container header with navigation support
  - Updated statistics card to show monthly data
  - Improved selection box filtering to avoid duplicate options
  - Enhanced form component interaction experience

- Code Quality Improvements
  - Split note form page save method into create/update
  - Added type-safe handling
  - Optimized data deletion process with validation
  - Improved code maintainability and readability

### Internationalization Improvements
- Added multilingual support for new texts like "Current Month"
- Updated Chinese/Traditional Chinese/English translations

### Bug Fixes
- Fixed duplicate "Add New" option in filtered selection boxes
- Fixed fund account selection logic
- Fixed symbol matching mechanism

## [1.0.0-alpha.7] - 2025-03-04

### Technical Improvements
- Enhanced statistics data management
  - Improved statistics data loading with event-driven auto-updates
  - Optimized data synchronization during book switching
  - Enhanced statistics data loading performance and reliability
  - Improved state management, reduced redundant code
  - Optimized memory usage, prevented memory leaks

- Improved category statistics list
  - Limited default display count for faster page loading
  - Added "View More" functionality
  - Supported customizable default display count
  - Added internationalization for "Collapse" and "View More"
  
- Enhanced statistics page layout
  - Added book statistics card showing total income, expenses, and balance
  - Optimized data loading for better page responsiveness
  - Improved state management for better code maintainability
  - Added time range selection for "Last Day", "This Month", and "All"
  - Optimized statistics card layout, adjusted expense and income display order

### Bug Fixes
- Fixed statistics data not loading during app initialization
- Fixed statistics not updating immediately when switching books

## [1.0.0-alpha.6] - 2025-03-03

### UI Improvements
- Comprehensive optimization of statistical charts
  - Replaced FL Chart with Syncfusion Flutter Charts
  - Implemented modern pie chart design
  - Added cool-toned tech-eco theme color scheme
  - Enhanced chart animations and interactions
  - Improved data label display

### Technical Improvements
- Enhanced version management
  - Used package_info_plus for dynamic version retrieval
  - Removed hardcoded version numbers
- Updated dependency versions
- Optimized code structure and performance

## [1.0.0-alpha.5] - 2025-03-03

### New Features
- Added category pie chart in statistics page
- Enhanced data visualization capabilities
- Added income and expense category statistics

### Improvements
- Optimized statistics data loading performance
- Enhanced empty state display
- Improved UI responsiveness

### Bug Fixes
- Fixed statistics calculation errors
- Fixed theme switching display issues
- Fixed missing internationalization texts

## [1.0.0-alpha.4] - 2025-03-02

### Changed
- Optimized BookStatisticCard component design and functionality
  - Added default display mode parameter
  - Updated date format
  - Removed toggle button for simpler design
  - Converted to StatelessWidget
  - Enhanced visual effects
  - Added internationalization support for total label

## [1.0.0-alpha.3] - 2024-03-01

### UI Improvements
- Enhanced debt container layout, highlighting receivable/payable amounts
- De-emphasized total amount display as secondary information
- Added debt progress bar for intuitive completion status
- Improved debt type labels and icons

### Feature Improvements
- Added automatic sync on app startup
- Enhanced number formatting with thousand separators
- Improved debt management workflow

### Bug Fixes
- Fixed Android signing configuration
- Fixed debt amount calculation
- Fixed various layout issues

## [1.0.0-alpha.2] - 2024-03-01

### New Features
- Added debt management
- Added multilingual support
- Added data backup and restore

### Improvements
- Enhanced user interface
- Improved application performance
- Enhanced data synchronization

### Bug Fixes
- Fixed book switching issues
- Fixed data import errors
- Fixed UI display anomalies

## [1.0.0-alpha.1] - 2024-03-01

### Initial Release
- Basic accounting functionality
- Multi-book management
- Data statistics and analysis
- Basic settings functionality