import 'dart:convert';
import '../lib/core/ledger.dart';

void check(bool condition, String description) {
  if (!condition) throw StateError('FAIL: $description');
  print('PASS: $description');
}

void invalid(void Function() task, String description) {
  try {
    task();
  } on FormatException {
    print('PASS: $description');
    return;
  }
  throw StateError('FAIL: $description');
}

void main() {
  final l = Ledger.empty();
  final cash = Entry(id: 'cash', name: 'Cash', type: 'Cash', amount: 100000);
  final bank = Entry(
    id: 'bank',
    name: 'Bank',
    type: 'Bank account',
    amount: 200000,
  );
  final usd = Entry(
    id: 'usd',
    name: 'USD account',
    type: 'Bank account',
    currency: 'USD',
  );
  final food = l
      .items('categories')
      .firstWhere((c) => c.name == 'Food & dining');
  final salary = l.items('categories').firstWhere((c) => c.name == 'Salary');
  var a = l.put('accounts', cash).put('accounts', bank).put('accounts', usd);
  a.validate();
  check(parseAmount('12.34') == 1234, 'exact decimal parsing');
  check(parseAmount('-0.01', signed: true) == -1, 'negative minor unit');
  invalid(() => parseAmount('1.001'), 'reject fractional minor unit');
  check(money(25966600, 'NPR') == 'Rs. 2,59,666', 'NPR digit grouping');
  check(money(-101, 'GBP') == '−£1.01', 'signed formatting');
  check(
    a.total('Income', a.transactions()) == 0,
    'opening balances are not income',
  );
  final expense = Entry(
    id: 'expense',
    name: 'Lunch',
    type: 'Expense',
    account: 'cash',
    category: food.id,
    amount: 12000,
    date: '2026-12-20',
  );
  final income = Entry(
    id: 'income',
    name: 'Salary',
    type: 'Income',
    account: 'bank',
    category: salary.id,
    amount: 100000,
    date: '2026-12-01',
  );
  final transfer = Entry(
    id: 'transfer',
    name: 'Wallet funding',
    type: 'Transfer',
    account: 'bank',
    destination: 'cash',
    amount: 50000,
    date: '2026-12-02',
  );
  a = a
      .put('transactions', expense)
      .put('transactions', income)
      .put('transactions', transfer);
  a.validate();
  check(a.balance(cash) == 138000, 'expense and incoming transfer');
  check(a.balance(bank) == 250000, 'income and outgoing transfer');
  check(
    a.total('Income', a.transactions()) == 100000 &&
        a.total('Expense', a.transactions()) == 12000,
    'transfers excluded from income and expenses',
  );
  invalid(
    () => a
        .put('transactions', transfer.withChanges({'destination': 'usd'}))
        .validate(),
    'cross-currency transfer rejected',
  );
  invalid(
    () => a
        .put('transactions', transfer.withChanges({'destination': 'bank'}))
        .validate(),
    'same-account transfer rejected',
  );
  final budget = Entry(
    id: 'budget',
    name: food.name,
    category: food.id,
    amount: 20000,
    period: '2026-12',
  );
  a = a.put('budgets', budget);
  check(a.spent(budget) == 12000, 'category budget usage');
  invalid(
    () => a.put('budgets', budget.withChanges({'id': 'duplicate'})).validate(),
    'overlapping budget rejected',
  );
  a = a.put('transactions', expense.withChanges({'amount': 18000}));
  check(
    a.spent(budget) == 18000 && a.balance(cash) == 132000,
    'edits recalculate balance and budget',
  );
  a = a.remove('transactions', expense.id);
  check(
    a.spent(budget) == 0 && a.balance(cash) == 150000,
    'deletion reverses exact effect',
  );
  invalid(
    () => a.remove('accounts', 'cash').validate(),
    'referenced account cannot be deleted',
  );
  final goal = Entry(
    id: 'goal',
    name: 'Holiday',
    amount: 50000,
    date: '2027-06-01',
  );
  a = a
      .put('goals', goal)
      .put(
        'contributions',
        Entry(
          id: 'contribution',
          name: 'Holiday',
          amount: 10000,
          relation: goal.id,
          date: '2026-12-20',
        ),
      );
  check(
    a.saved(goal) == 10000 && a.balance(cash) == 150000,
    'goal allocation does not affect accounts',
  );
  invalid(
    () => a
        .put(
          'contributions',
          Entry(
            id: 'withdraw',
            name: 'Holiday',
            amount: -10001,
            relation: goal.id,
            date: '2026-12-20',
          ),
        )
        .validate(),
    'withdrawal cannot exceed savings',
  );
  final bill = Entry(
    id: 'bill',
    name: 'Rent',
    account: 'cash',
    category: food.id,
    amount: 2000,
    date: '2026-01-31',
    period: '2026-01-31',
    frequency: 'Monthly',
  );
  a = a.put('bills', bill);
  check(a.balance(cash) == 150000, 'due bill is not automatically paid');
  a = a.pay(bill, '2026-01-31');
  a.validate();
  check(
    a.balance(cash) == 148000 && a.find('bills', 'bill')!.date == '2026-02-28',
    'bill payment creates one expense and advances schedule',
  );
  invalid(() => a.pay(bill, '2026-01-31'), 'stale payment retry blocked');
  check(
    nextDue('2026-02-28', 'Monthly', anchor: '2026-01-31') == '2026-03-31',
    'month-end anchor restored',
  );
  check(nextDue('2024-01-31', 'Monthly') == '2024-02-29', 'leap year');
  check(
    a.transactions(month: '2026-12').length == 2,
    'calendar month filtering',
  );
  final restored = Ledger.fromJson(
    jsonDecode(a.encode()) as Map<String, dynamic>,
  );
  check(
    restored.balance(cash) == a.balance(cash) &&
        restored.saved(goal) == a.saved(goal),
    'JSON round trip',
  );
  invalid(
    () => Ledger.fromJson({'version': 99}),
    'unsupported backup rejected',
  );
  check(a.csv().contains('Date,Type,Name,Amount,Currency'), 'CSV header');
  check(
    a.csv().contains('"Transfer"') && a.csv().contains('"NPR"'),
    'CSV contains real transaction and currency',
  );
  print('All ledger smoke tests passed.');
}
