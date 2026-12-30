import 'package:clsswjz_gui/database/database.dart';
import 'package:clsswjz_gui/database/tables/account_book_table.dart';
import 'package:clsswjz_gui/database/tables/account_item_table.dart';
import 'package:clsswjz_gui/enums/account_type.dart';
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

    await db
        .into(db.accountBookTable)
        .insert(AccountBookTable.toCreateCompanion(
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

  test('update companion supports Value(null) to clear nullable fields',
      () async {
    await db.into(db.accountBookTable).insert(AccountBookTable.toCreateCompanion(
          'u1',
          name: 'book',
          currencySymbol: '¥',
          openingCashBalance: 100,
        ));

    final book = await db.select(db.accountBookTable).getSingle();
    await (db.update(db.accountBookTable)..where((t) => t.id.equals(book.id)))
        .write(AccountBookTable.toUpdateCompanion('u1',
            openingCashBalance: const Value(null)));

    final updated = await db.select(db.accountBookTable).getSingle();
    expect(updated.openingCashBalance, isNull);
  });

  test('toJsonString writes nullable new fields when present, skips when absent',
      () {
    final createJson = AccountBookTable.toJsonString(
      AccountBookTable.toCreateCompanion('u1',
          name: 'b', currencySymbol: '¥', bookType: 'NORMAL'),
    );
    expect(createJson.contains('"bookType":"NORMAL"'), isTrue);
    expect(createJson.contains('openingCashBalance'), isFalse);

    final clearJson = AccountBookTable.toJsonString(
      AccountBookTable.toUpdateCompanion('u1',
          openingCashBalance: const Value(null)),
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
    expect(AccountItemTable.toJsonString(excluded).contains('"excludeFromStats":true'),
        isTrue);
  });
}
