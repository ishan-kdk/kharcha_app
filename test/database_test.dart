import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharcha/core/ledger.dart';
import 'package:kharcha/core/sqlite_repository.dart';

void main() {
  test(
    'SQLite repository preserves isolated workspaces and atomic validation',
    () async {
      final db = LocalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final l = Ledger.empty()
          .copy(started: true, name: 'Test')
          .put(
            'accounts',
            const Entry(id: 'cash', name: 'Cash', type: 'Cash', amount: 1000),
          );
      await db.save('guest', l);
      final loaded = await db.load('guest');
      expect(loaded.name, 'Test');
      expect(loaded.balance(loaded.items('accounts').single), 1000);
      expect((await db.load('other')).items('accounts'), isEmpty);
      final bad = l.put(
        'transactions',
        const Entry(
          id: 'bad',
          name: 'Unlinked',
          type: 'Expense',
          currency: 'NPR',
          account: 'missing',
          amount: 100,
          date: '2026-12-21',
        ),
      );
      await expectLater(db.save('guest', bad), throwsFormatException);
      expect((await db.load('guest')).items('transactions'), isEmpty);
    },
  );
}
