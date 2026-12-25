import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharcha/core/ledger.dart';
import 'package:kharcha/core/sync_merge.dart';

void main() {
  test('Demo has real calculated data and valid independent relationships', () {
    final a = demoLedger(), b = demoLedger();
    a.validate();
    b.validate();
    expect(a.items('accounts').length, 2);
    expect(a.total('Income', a.items('transactions')), 7000000);
    expect(a.items('accounts').first.id, isNot(b.items('accounts').first.id));
  });
  test('Three-way sync merges independent edits and tombstones', () {
    final base = demoLedger();
    final t = base.items('transactions').first,
        other = base.items('transactions')[1];
    final local = base.remove('transactions', t.id);
    final remote = base.put(
      'transactions',
      other.withChanges({'name': 'Updated'}),
    );
    final merged = mergeWorkspaces(base, local, remote);
    expect(merged.find('transactions', t.id), isNull);
    expect(merged.find('transactions', other.id)?.name, 'Updated');
    expect(
      merged.items('transactions').length,
      base.items('transactions').length - 1,
    );
  });
  test(
    'Three-way sync detects same-ID edit conflict and delete-edit conflict',
    () {
      final base = demoLedger(), t = base.items('transactions').first;
      final local = base.put('transactions', t.withChanges({'amount': 500}));
      final remote = base.put('transactions', t.withChanges({'amount': 600}));
      expect(() => mergeWorkspaces(base, local, remote), throwsFormatException);
      expect(
        () => mergeWorkspaces(base, base.remove('transactions', t.id), remote),
        throwsFormatException,
      );
    },
  );
  test('Receipt backward compatibility and validation', () {
    final l = demoLedger(), t = l.items('transactions').first;
    final data = base64Encode([137, 80, 78, 71, 13, 10, 26, 10, 1, 2, 3, 4]);
    final receipt = l.put(
      'transactions',
      t.withChanges({'receipt': data, 'receiptName': 'receipt.png'}),
    );
    receipt.validate();
    final restored = Ledger.fromJson(
      jsonDecode(receipt.encode()) as Map<String, dynamic>,
    );
    expect(restored.find('transactions', t.id)?.receipt, data);
    expect(
      () => l
          .put(
            'transactions',
            t.withChanges({'receipt': 'YmFk', 'receiptName': 'bad.png'}),
          )
          .validate(),
      throwsFormatException,
    );
    final legacy = t.toJson()
      ..remove('receipt')
      ..remove('receiptName')
      ..remove('endDate')
      ..remove('remind');
    expect(Entry.fromJson(legacy).receipt, '');
    expect(Entry.fromJson(legacy).remind, isTrue);
  });
  test('Bill end date stops recurrence and reversal restores due date', () {
    final l = demoLedger(), b = l.items('bills').single;
    final limited = l.put('bills', b.withChanges({'endDate': b.date}));
    final paid = limited.pay(limited.find('bills', b.id)!, today());
    expect(paid.find('bills', b.id)?.active, isFalse);
    final payment = paid.items('payments').single;
    final reversed = paid.reversePayment(payment.relation);
    expect(reversed.find('bills', b.id)?.date, b.date);
    expect(reversed.find('bills', b.id)?.active, isTrue);
    expect(reversed.items('payments'), isEmpty);
    expect(
      reversed.items('transactions').length,
      l.items('transactions').length,
    );
  });
  test('Historical balance excludes subsequent transactions', () {
    final l = demoLedger(), a = l.items('accounts').first;
    final next = l.put(
      'transactions',
      Entry(
        id: uid(),
        name: 'Tomorrow',
        type: 'Income',
        amount: 5000,
        account: a.id,
        category: l
            .items('categories')
            .firstWhere((e) => e.type == 'Income')
            .id,
        date: day(dateOf(today()).add(const Duration(days: 1))),
      ),
    );
    expect(next.balance(a), l.balance(a) + 5000);
    expect(next.balance(a, at: today()), l.balance(a, at: today()));
  });
}
