import 'package:drift/drift.dart' hide Column;
import '../database/database.dart';
import '../enums/account_type.dart';
import '../enums/book_type.dart';
import '../manager/dao_manager.dart';
import '../manager/database_manager.dart';
import '../models/common.dart';
import '../models/vo/book_meta.dart';
import '../models/vo/user_book_vo.dart';
import '../utils/collection_util.dart';
import '../utils/id_util.dart';
import 'base_service.dart';

class AccountBookService extends BaseService {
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
    final effectiveType =
        existingBookType ?? newBookType ?? BookType.normal.code;
    final effectiveYear =
        existingBookType == null ? newYearlyYear : existingYearlyYear;

    if (effectiveType == BookType.yearly.code) {
      if (effectiveYear == null ||
          effectiveYear < 1970 ||
          effectiveYear > 2100) {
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

  /// 年度账本实时现金净值 = 起始现金净值 + Σ(未标记「不计入收支」的收入/支出账目金额)
  /// 转账/债务（TRANSFER）类账目不计入（与统计结余口径一致；债务可跨年，不参与年度收支净值）
  Future<double> getCurrentCashBalance(String bookId) async {
    final db = DatabaseManager.db;
    final book = await DaoManager.bookDao.findById(bookId);
    if (book == null) return 0;
    final opening = book.openingCashBalance ?? 0.0;
    final query = db.selectOnly(db.accountItemTable)
      ..addColumns([db.accountItemTable.amount.sum()])
      ..where(db.accountItemTable.accountBookId.equals(bookId) &
          db.accountItemTable.excludeFromStats.equals(false) &
          db.accountItemTable.type.isIn([
            AccountItemType.income.code,
            AccountItemType.expense.code,
          ]));
    final row = await query.getSingle();
    final sum = row.read(db.accountItemTable.amount.sum()) ?? 0.0;
    return opening + sum;
  }

  /// 获取账本信息
  Future<BookMetaVO?> getBookMeta(String userId, String bookId) async {
    UserBookVO? userBook = await getAccountBook(userId, bookId);
    return toBookMeta(userBook);
  }

  /// 获取账本信息
  Future<BookMetaVO?> toBookMeta(UserBookVO? userBook) async {
    if (userBook == null) {
      return null;
    }

    List<AccountFund> funds = await DaoManager.fundDao.listByBook(userBook.id);
    List<AccountCategory> categories =
        await DaoManager.categoryDao.listByBook(userBook.id);
    List<AccountSymbol> symbols =
        await DaoManager.symbolDao.listByBook(userBook.id);
    List<AccountShop> shops = await DaoManager.shopDao.listByBook(userBook.id);


    return BookMetaVO(
      bookInfo: userBook,
      funds: funds,
      categories: categories,
      symbols: symbols,
      shops: shops,
    );
  }

  /// 获取账本信息
  Future<UserBookVO?> getAccountBook(String userId, String bookId) async {
    // 1. 从关联表中查询用户的账本权限
    final userBooks = await (DatabaseManager.db.select(DatabaseManager.db.relAccountbookUserTable)
          ..where((tbl) => tbl.accountBookId.equals(bookId)))
        .get();

    if (userBooks.isEmpty) {
      return null;
    }

    final book = await DaoManager.bookDao.findById(bookId);
    if (book == null) {
      return null;
    }

    final userIds = userBooks.map((e) => e.userId).toList();

    final userMap = CollectionUtil.toMap(
      await DaoManager.userDao.findByIds(userIds.toList()),
      (e) => e.id,
    );

    final userBook = userBooks.firstWhere(
      (ub) => ub.userId == book.createdBy,
    );

    final members = userBooks
        .where((m) => m.accountBookId == book.id && m.userId != book.createdBy)
        .map((m) => BookMemberVO(
              id: m.id,
              userId: m.userId,
              nickname: userMap[m.userId]?.nickname,
              permission: AccountBookPermissionVO.fromRelAccountbookUser(m),
            ))
        .toList();

    return UserBookVO.fromAccountBook(
      accountBook: book,
      permission: AccountBookPermissionVO.fromRelAccountbookUser(userBook),
      updatedByName: userMap[book.updatedBy]?.nickname,
      createdByName: userMap[book.createdBy]?.nickname,
      members: members,
    );
  }

  /// 根据邀请码生成默认成员
  Future<OperateResult<BookMemberVO>> gernerateDefaultMemberByInviteCode(
      String inviteCode) async {
    final user = await DaoManager.userDao.findByInviteCode(inviteCode);
    if (user == null) {
      return OperateResult.failWithMessage(message: '用户不存在');
    }

    return OperateResult.success(BookMemberVO(
      id: IdUtil.genId(),
      userId: user.id,
      nickname: user.nickname,
      permission: AccountBookPermissionVO(
        canViewBook: true,
        canEditBook: false,
        canDeleteBook: false,
        canViewItem: true,
        canEditItem: false,
        canDeleteItem: false,
      ),
    ));
  }

  /// 获取用户的账本列表及权限
  Future<List<UserBookVO>> getBooksByUserId(String userId) async {
    // 1. 从关联表中查询用户的账本权限
    final userBooks = await (DatabaseManager.db.select(DatabaseManager.db.relAccountbookUserTable)
          ..where((tbl) => tbl.userId.equals(userId)))
        .get();

    if (userBooks.isEmpty) {
      return [];
    }

    // 2. 获取所有账本ID
    final bookIds = userBooks.map((e) => e.accountBookId).toList();

    // 3. 查询账本详细信息，过滤被移出的账本（本地隐藏，保留数据）
    final books = await DaoManager.bookDao.findByIds(bookIds);
    final visibleBooks = books.where((b) => !b.isRemoved).toList();
    if (visibleBooks.isEmpty) {
      return [];
    }

    // 4. 查询所有账本的成员关系（基于可见账本）
    final allBookMembers = await (DatabaseManager.db.select(DatabaseManager.db.relAccountbookUserTable)
          ..where((tbl) =>
              tbl.accountBookId.isIn(visibleBooks.map((e) => e.id).toList())))
        .get();

    // 5. 获取所有用户ID（包括创建者、更新者和成员）
    final userIds = {
      ...books.map((e) => e.createdBy),
      ...books.map((e) => e.updatedBy),
      ...allBookMembers.map((e) => e.userId),
    };

    // 6. 查询所有用户信息
    final userMap = CollectionUtil.toMap(
      await DaoManager.userDao.findByIds(userIds.toList()),
      (e) => e.id,
    );

    // 7. 组装VO对象
    final result = visibleBooks.map((book) {
      // 找到对应的权限记录
      final userBook = userBooks.firstWhere(
        (ub) => ub.accountBookId == book.id,
      );

      // 获取账本成员（排除创建者）
      final members = allBookMembers
          .where(
              (m) => m.accountBookId == book.id && m.userId != book.createdBy)
          .map((m) => BookMemberVO(
                id: m.id,
                userId: m.userId,
                nickname: userMap[m.userId]?.nickname,
                permission: AccountBookPermissionVO.fromRelAccountbookUser(m),
              ))
          .toList();

      return UserBookVO.fromAccountBook(
        accountBook: book,
        permission: AccountBookPermissionVO.fromRelAccountbookUser(userBook),
        updatedByName: userMap[book.updatedBy]?.nickname,
        createdByName: userMap[book.createdBy]?.nickname,
        members: members,
      );
    }).toList();

    return result;
  }

  /// 检查账本名称是否重复
  /// [bookName] 账本名称
  /// [userId] 用户ID
  /// [bookId] 账本ID（更新时传入，新增时不传）
  Future<OperateResult<void>> checkBookName({
    required String bookName,
    required String userId,
    String? bookId,
  }) async {
    try {
      String checkUserId = userId;
      if (bookId != null) {
        // 1. 获取用户的所有账本
        final book = await DaoManager.bookDao.findById(bookId);
        if (book != null) {
          checkUserId = book.createdBy;
        } else {
          return OperateResult.failWithMessage(message: '账本不存在');
        }
      }

      final books = await DaoManager.bookDao.findByCreatedBy(checkUserId);

      // 2. 检查是否存在同名账本（只检查当前用户创建的账本）
      final existingBook = books
          .where((book) =>
              book.name == bookName &&
              book.createdBy == userId &&
              (bookId == null || book.id != bookId))
          .toList();

      if (existingBook.isNotEmpty) {
        return OperateResult.failWithMessage(message: '您已创建过同名账本');
      }
      return OperateResult.success(null);
    } catch (e) {
      return OperateResult.failWithMessage(
          message: '检查账本名称失败：$e', exception: e as Exception);
    }
  }
}
