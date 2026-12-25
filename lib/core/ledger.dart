import 'dart:convert';
import 'dart:math';

const kinds = [
  'accounts',
  'categories',
  'transactions',
  'budgets',
  'goals',
  'contributions',
  'bills',
  'payments',
];
const currencies = ['NPR', 'GBP', 'USD', 'EUR', 'INR'];
const expenseCategories = [
  'Food & dining',
  'Groceries',
  'Housing',
  'Transport',
  'Shopping',
  'Healthcare',
  'Education',
  'Entertainment',
  'Utilities',
  'Travel',
  'Personal care',
  'Other',
];
const incomeCategories = [
  'Salary',
  'Freelance',
  'Business',
  'Investments',
  'Gifts',
  'Other',
];
const frequencies = ['Daily', 'Weekly', 'Monthly', 'Quarterly', 'Yearly'];
const maxAmount = 9000000000000;
String uid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final hex = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

String day(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String today() =>
    day(DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 45)));
String monthOf(String date) => date.substring(0, 7);
DateTime dateOf(String date) {
  final parsed = DateTime.tryParse(date);
  if (parsed == null || day(parsed) != date)
    throw FormatException('Invalid date: $date');
  return parsed;
}

int parseAmount(String value, {bool signed = false}) {
  final s = value.trim();
  if (!RegExp(
    signed ? r'^-?\d+(\.\d{1,2})?$' : r'^\d+(\.\d{1,2})?$',
  ).hasMatch(s)) {
    throw const FormatException(
      'Enter an amount with up to two decimal places.',
    );
  }
  final negative = s.startsWith('-');
  final parts = s.replaceFirst('-', '').split('.');
  final whole = int.tryParse(parts.first);
  if (whole == null || whole > maxAmount ~/ 100)
    throw const FormatException('Amount is too large.');
  final minor =
      whole * 100 +
      (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
  if (minor > maxAmount) throw const FormatException('Amount is too large.');
  return negative ? -minor : minor;
}

String amountInput(int value) =>
    '${value < 0 ? '-' : ''}${value.abs() ~/ 100}.${(value.abs() % 100).toString().padLeft(2, '0')}';
String money(int minor, String currency, {bool hide = false}) {
  if (hide) return '••••••';
  final symbol = currency == 'NPR'
      ? 'Rs. '
      : currency == 'GBP'
      ? '£'
      : currency == 'USD'
      ? '\$'
      : currency == 'EUR'
      ? '€'
      : '₹';
  final digits = (minor.abs() ~/ 100).toString();
  final groups = <String>[];
  var end = digits.length, width = 3;
  while (end > 0) {
    final start = max(0, end - width);
    groups.insert(0, digits.substring(start, end));
    end = start;
    if (currency == 'NPR' || currency == 'INR') width = 2;
  }
  final whole = groups.join(',');
  return '${minor < 0 ? '−' : ''}$symbol$whole${minor % 100 == 0 ? '' : '.${(minor.abs() % 100).toString().padLeft(2, '0')}'}';
}

class Entry {
  final String id,
      name,
      type,
      currency,
      account,
      category,
      destination,
      date,
      note,
      relation,
      frequency,
      period,
      icon,
      receipt,
      receiptName,
      endDate;
  final bool remind;
  final int amount, color;
  final bool active;
  const Entry({
    required this.id,
    required this.name,
    this.type = '',
    this.currency = 'NPR',
    this.account = '',
    this.category = '',
    this.destination = '',
    this.date = '',
    this.note = '',
    this.relation = '',
    this.frequency = '',
    this.period = '',
    this.icon = 'wallet',
    this.receipt = '',
    this.receiptName = '',
    this.endDate = '',
    this.remind = true,
    this.amount = 0,
    this.color = 0xff087c68,
    this.active = true,
  });
  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'type': type,
    'currency': currency,
    'account': account,
    'category': category,
    'destination': destination,
    'date': date,
    'note': note,
    'relation': relation,
    'frequency': frequency,
    'period': period,
    'icon': icon,
    'receipt': receipt,
    'receiptName': receiptName,
    'endDate': endDate,
    'remind': remind,
    'amount': amount,
    'color': color,
    'active': active,
  };
  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
    id: j['id'] as String,
    name: j['name'] as String,
    type: j['type'] as String,
    currency: j['currency'] as String,
    account: j['account'] as String,
    category: j['category'] as String,
    destination: j['destination'] as String,
    date: j['date'] as String,
    note: j['note'] as String,
    relation: j['relation'] as String,
    frequency: j['frequency'] as String,
    period: j['period'] as String,
    icon: j['icon'] as String,
    receipt: j['receipt'] as String? ?? '',
    receiptName: j['receiptName'] as String? ?? '',
    endDate: j['endDate'] as String? ?? '',
    remind: j['remind'] as bool? ?? true,
    amount: j['amount'] as int,
    color: j['color'] as int,
    active: j['active'] as bool,
  );
  Entry withChanges(Map<String, Object> changes) =>
      Entry.fromJson({...toJson(), ...changes});
}

class Ledger {
  final Map<String, List<Entry>> data;
  final String name, currency, theme;
  final bool hide, reminders, started;
  Ledger({
    required Map<String, List<Entry>> data,
    this.name = '',
    this.currency = 'NPR',
    this.theme = 'System',
    this.hide = false,
    this.reminders = true,
    this.started = false,
  }) : data = Map<String, List<Entry>>.unmodifiable({
         for (final k in kinds)
           k: List<Entry>.unmodifiable(data[k] ?? <Entry>[]),
       });
  factory Ledger.empty() => Ledger(
    data: {
      'categories': [
        for (final n in expenseCategories)
          Entry(
            id: uid(),
            name: n,
            type: 'Expense',
            icon: categoryIcon(n),
            color: categoryColor(n),
          ),
        for (final n in incomeCategories)
          Entry(
            id: uid(),
            name: n,
            type: 'Income',
            icon: 'income',
            color: 0xff087c68,
          ),
      ],
    },
  );
  List<Entry> items(String kind) => data[kind]!;
  Entry? find(String kind, String id) =>
      items(kind).where((e) => e.id == id).firstOrNull;
  String label(String kind, String id) => find(kind, id)?.name ?? '—';
  Ledger copy({
    Map<String, List<Entry>>? data,
    String? name,
    String? currency,
    String? theme,
    bool? hide,
    bool? reminders,
    bool? started,
  }) => Ledger(
    data: data ?? this.data,
    name: name ?? this.name,
    currency: currency ?? this.currency,
    theme: theme ?? this.theme,
    hide: hide ?? this.hide,
    reminders: reminders ?? this.reminders,
    started: started ?? this.started,
  );
  Ledger put(String kind, Entry entry) => copy(
    data: {
      ...data,
      kind: [...items(kind).where((e) => e.id != entry.id), entry],
    },
  );
  Ledger remove(String kind, String id) => copy(
    data: {...data, kind: items(kind).where((e) => e.id != id).toList()},
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    'profile': {
      'name': name,
      'currency': currency,
      'theme': theme,
      'hide': hide,
      'reminders': reminders,
      'started': started,
    },
    'records': {
      for (final k in kinds) k: items(k).map((e) => e.toJson()).toList(),
    },
  };
  factory Ledger.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1)
      throw const FormatException('Unsupported backup version.');
    final p = json['profile'] as Map<String, dynamic>;
    final records = json['records'] as Map<String, dynamic>;
    if (!kinds.every(records.containsKey))
      throw const FormatException('Missing records.');
    final l = Ledger(
      data: {
        for (final k in kinds)
          k: (records[k] as List)
              .map((e) => Entry.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList(),
      },
      name: p['name'] as String,
      currency: p['currency'] as String,
      theme: p['theme'] as String,
      hide: p['hide'] as bool,
      reminders: p['reminders'] as bool,
      started: p['started'] as bool,
    );
    l.validate();
    return l;
  }
  String encode() => jsonEncode(toJson());
  void validate() {
    void check(bool ok, String message) {
      if (!ok) throw FormatException(message);
    }

    check(currencies.contains(currency), 'Unsupported currency.');
    check(['System', 'Light', 'Dark'].contains(theme), 'Invalid theme.');
    final ids = <String>{};
    var receiptTotal = 0;
    for (final k in kinds) {
      for (final e in items(k)) {
        check(
          e.id.isNotEmpty && ids.add(e.id),
          'Duplicate or missing record ID.',
        );
        check(
          e.name.trim().isNotEmpty && e.name.length <= 200,
          'Invalid name.',
        );
        check(currencies.contains(e.currency), 'Unsupported currency.');
        check(e.amount.abs() <= maxAmount, 'Amount too large.');
        if (k != 'accounts' && k != 'contributions' && k != 'categories')
          check(e.amount > 0, 'Amount must be positive.');
        if (e.date.isNotEmpty) dateOf(e.date);
        if (e.receipt.isNotEmpty) {
          check(
            k == 'transactions' &&
                e.receiptName.isNotEmpty &&
                e.receiptName.length <= 180 &&
                e.receipt.length <= 1400000,
            'Invalid receipt attachment.',
          );
          final bytes = base64Decode(e.receipt);
          check(
            bytes.length <= 1024 * 1024 && isReceiptImage(bytes),
            'Receipt must be a JPG, PNG or WebP image up to 1 MB.',
          );
          receiptTotal += bytes.length;
          check(
            receiptTotal <= 12 * 1024 * 1024,
            'Workspace receipt storage exceeds 12 MB.',
          );
        }
        if (e.endDate.isNotEmpty) {
          dateOf(e.endDate);
          check(
            k == 'bills' && (!e.active || e.endDate.compareTo(e.date) >= 0),
            'End date must not precede the next due date.',
          );
        }
        if (k == 'accounts')
          check(
            [
              'Cash',
              'Bank account',
              'Savings account',
              'Digital wallet',
              'Other',
            ].contains(e.type),
            'Invalid account type.',
          );
        if (k == 'categories')
          check(
            ['Income', 'Expense'].contains(e.type),
            'Invalid category type.',
          );
        if (k == 'transactions') {
          check(
            ['Expense', 'Income', 'Transfer'].contains(e.type) &&
                e.date.isNotEmpty,
            'Invalid transaction.',
          );
          check(
            find('accounts', e.account)?.currency == e.currency,
            'Missing account or currency mismatch.',
          );
          if (e.type == 'Transfer') {
            check(
              e.account != e.destination &&
                  find('accounts', e.destination)?.currency == e.currency,
              'Transfer accounts must be different and use the same currency.',
            );
            check(e.category.isEmpty, 'Transfers cannot have a category.');
          } else {
            check(
              find('categories', e.category)?.type == e.type,
              'Choose a matching category.',
            );
            check(e.destination.isEmpty, 'Invalid destination.');
          }
        }
        if (k == 'budgets') {
          check(
            find('categories', e.category)?.type == 'Expense',
            'Choose an expense category.',
          );
          check(
            RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(e.period),
            'Invalid budget month.',
          );
          check(
            items(k)
                    .where(
                      (b) =>
                          b.category == e.category &&
                          b.currency == e.currency &&
                          b.period == e.period,
                    )
                    .length ==
                1,
            'A budget already exists for this category, currency and month.',
          );
        }
        if (k == 'goals') check(e.date.isNotEmpty, 'Choose a goal date.');
        if (k == 'contributions')
          check(
            find('goals', e.relation)?.currency == e.currency &&
                e.amount != 0 &&
                e.date.isNotEmpty,
            'Invalid goal contribution.',
          );
        if (k == 'bills')
          check(
            e.date.isNotEmpty &&
                frequencies.contains(e.frequency) &&
                find('accounts', e.account)?.currency == e.currency &&
                find('categories', e.category)?.type == 'Expense',
            'Invalid bill details.',
          );
        if (k == 'payments') {
          final t = find('transactions', e.relation);
          check(
            t != null &&
                t.type == 'Expense' &&
                t.currency == e.currency &&
                t.amount == e.amount &&
                t.date == e.date,
            'Invalid bill payment.',
          );
          check(
            items(k).where((p) => p.relation == e.relation).length == 1,
            'Duplicate payment.',
          );
        }
      }
    }
    for (final g in items('goals')) {
      check(saved(g) >= 0, 'Withdrawal exceeds saved amount.');
    }
  }

  int balance(Entry account, {String? at}) => items('transactions')
      .where((t) => at == null || t.date.compareTo(at) <= 0)
      .fold(
        account.amount,
        (sum, t) =>
            sum +
            (t.account == account.id
                ? (t.type == 'Income' ? t.amount : -t.amount)
                : 0) +
            (t.type == 'Transfer' && t.destination == account.id
                ? t.amount
                : 0),
      );
  List<Entry> transactions({
    String? month,
    String? start,
    String? end,
    String? currency,
  }) =>
      items('transactions')
          .where(
            (t) =>
                (month == null || monthOf(t.date) == month) &&
                (start == null || t.date.compareTo(start) >= 0) &&
                (end == null || t.date.compareTo(end) <= 0) &&
                (currency == null || t.currency == currency),
          )
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
  int total(String type, Iterable<Entry> entries) =>
      entries.where((t) => t.type == type).fold(0, (s, t) => s + t.amount);
  int spent(Entry b) => transactions(month: b.period, currency: b.currency)
      .where((t) => t.type == 'Expense' && t.category == b.category)
      .fold(0, (s, t) => s + t.amount);
  int saved(Entry g) => items(
    'contributions',
  ).where((e) => e.relation == g.id).fold(0, (s, e) => s + e.amount);
  bool paymentLinked(String transaction) =>
      items('payments').any((p) => p.relation == transaction);
  Ledger pay(Entry bill, String paymentDate) {
    final current = find('bills', bill.id);
    if (current == null || !current.active || current.date != bill.date)
      throw const FormatException('Bill changed. Refresh and try again.');
    dateOf(paymentDate);
    final txn = Entry(
      id: uid(),
      name: bill.name,
      type: 'Expense',
      amount: bill.amount,
      currency: bill.currency,
      account: bill.account,
      category: bill.category,
      date: paymentDate,
      note: 'Recurring bill payment',
    );
    final payment = Entry(
      id: uid(),
      name: bill.name,
      amount: bill.amount,
      currency: bill.currency,
      date: paymentDate,
      relation: txn.id,
      account: bill.id,
      period: bill.date,
    );
    final next = nextDue(bill.date, bill.frequency, anchor: bill.period);
    return put('transactions', txn)
        .put('payments', payment)
        .put(
          'bills',
          bill.withChanges({
            'date': next,
            'active': bill.endDate.isEmpty || next.compareTo(bill.endDate) <= 0,
          }),
        );
  }

  /// Reverse a paid bill without breaking the recurrence sequence.
  Ledger reversePayment(String transactionId) {
    final payment = items(
      'payments',
    ).where((p) => p.relation == transactionId).firstOrNull;
    if (payment == null) throw const FormatException('Payment not found.');
    final bill = find('bills', payment.account);
    var next = remove(
      'payments',
      payment.id,
    ).remove('transactions', transactionId);
    if (bill != null) {
      final expected = nextDue(
        payment.period,
        bill.frequency,
        anchor: bill.period,
      );
      if (bill.date != expected)
        throw const FormatException(
          'Reverse the latest payment first, or review the changed recurrence.',
        );
      next = next.put(
        'bills',
        bill.withChanges({'date': payment.period, 'active': true}),
      );
    }
    next.validate();
    return next;
  }

  int balanceAt(String currency, String date) => items('accounts')
      .where((a) => a.currency == currency)
      .fold(0, (sum, a) => sum + balance(a, at: date));

  String csv({Iterable<Entry>? rows}) {
    String quote(String s) => '"${s.replaceAll('"', '""')}"';
    String safe(String s) => RegExp(r'^[=+@\-\t\r]').hasMatch(s) ? "'$s" : s;
    return [
      'Date,Type,Name,Amount,Currency,Account,Destination,Category,Notes',
      for (final t in rows ?? transactions())
        [
          t.date,
          t.type,
          safe(t.name),
          amountInput(t.amount),
          t.currency,
          safe(label('accounts', t.account)),
          safe(label('accounts', t.destination)),
          safe(label('categories', t.category)),
          safe(t.note),
        ].map(quote).join(','),
    ].join('\r\n');
  }
}

String nextDue(String date, String frequency, {String anchor = ''}) {
  final d = dateOf(date);
  if (frequency == 'Daily' || frequency == 'Weekly')
    return day(d.add(Duration(days: frequency == 'Daily' ? 1 : 7)));
  final step = frequency == 'Monthly'
      ? 1
      : frequency == 'Quarterly'
      ? 3
      : 12;
  final month = DateTime(d.year, d.month + step);
  final target = anchor.isEmpty ? d.day : dateOf(anchor).day;
  final last = DateTime(month.year, month.month + 1, 0).day;
  return day(DateTime(month.year, month.month, target > last ? last : target));
}

bool isReceiptImage(List<int> b) {
  if (b.length < 12) return false;
  return (b[0] == 0xff && b[1] == 0xd8 && b[2] == 0xff) ||
      (b.take(8).join(',') == '137,80,78,71,13,10,26,10') ||
      (String.fromCharCodes(b.take(4)) == 'RIFF' &&
          String.fromCharCodes(b.sublist(8, 12)) == 'WEBP');
}

String categoryIcon(String name) => switch (name) {
  'Food & dining' => 'food',
  'Groceries' => 'shopping',
  'Housing' => 'home',
  'Transport' => 'transport',
  'Healthcare' => 'health',
  'Education' => 'education',
  'Travel' => 'travel',
  'Shopping' => 'shopping',
  'Utilities' => 'bill',
  'Entertainment' => 'goal',
  'Personal care' => 'health',
  _ => 'tag',
};
int categoryColor(String name) => switch (name) {
  'Food & dining' => 0xffbc6a35,
  'Groceries' => 0xff337e66,
  'Housing' => 0xff4479a8,
  'Transport' => 0xff6855a9,
  'Shopping' => 0xffa34d77,
  'Healthcare' => 0xffb94b4e,
  'Education' => 0xff397c98,
  'Utilities' => 0xff8a6b36,
  'Travel' => 0xff4169a1,
  _ => 0xff087c68,
};

/// Isolated demo workspace. Never copied into guest or cloud.
Ledger demoLedger() {
  var l = Ledger.empty().copy(name: 'Demo', started: true);
  final cash = Entry(
    id: uid(),
    name: 'Cash wallet',
    type: 'Cash',
    amount: 500000,
  );
  final bank = Entry(
    id: uid(),
    name: 'Savings bank',
    type: 'Bank account',
    amount: 2500000,
  );
  l = l.put('accounts', cash).put('accounts', bank);
  final d = dateOf(today());
  String sampleDay(int ago) =>
      day(DateTime(d.year, d.month, (d.day - ago).clamp(1, 31).toInt()));
  Entry cat(String name, String type) =>
      l.items('categories').firstWhere((x) => x.name == name && x.type == type);
  for (final row in [
    ('Monthly salary', 'Income', 'Salary', 7000000, bank.id, 8),
    ('Groceries', 'Expense', 'Groceries', 620000, cash.id, 3),
    ('Rent', 'Expense', 'Housing', 1800000, bank.id, 6),
    ('Coffee with friends', 'Expense', 'Food & dining', 65000, cash.id, 1),
    ('Bus fares', 'Expense', 'Transport', 35000, cash.id, 0),
    ('Internet', 'Expense', 'Utilities', 150000, bank.id, 2),
  ]) {
    l = l.put(
      'transactions',
      Entry(
        id: uid(),
        name: row.$1,
        type: row.$2,
        category: cat(row.$3, row.$2).id,
        amount: row.$4,
        account: row.$5,
        date: sampleDay(row.$6),
      ),
    );
  }
  final food = cat('Groceries', 'Expense');
  l = l.put(
    'budgets',
    Entry(
      id: uid(),
      name: food.name,
      category: food.id,
      amount: 1000000,
      period: monthOf(today()),
    ),
  );
  final goal = Entry(
    id: uid(),
    name: 'Emergency fund',
    amount: 10000000,
    date: day(d.add(const Duration(days: 180))),
    icon: 'goal',
  );
  l = l
      .put('goals', goal)
      .put(
        'contributions',
        Entry(
          id: uid(),
          name: 'First contribution',
          amount: 3200000,
          date: today(),
          relation: goal.id,
        ),
      );
  l = l.put(
    'bills',
    Entry(
      id: uid(),
      name: 'Internet subscription',
      amount: 150000,
      account: bank.id,
      category: cat('Utilities', 'Expense').id,
      date: day(d.add(const Duration(days: 3))),
      period: today(),
      frequency: 'Monthly',
    ),
  );
  l.validate();
  return l;
}
