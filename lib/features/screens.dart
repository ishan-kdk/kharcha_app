import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../core/ledger.dart';
import '../core/store.dart';
import '../app/design.dart';
import 'forms.dart';
import 'settings.dart';

final selectedMonth = StateProvider<String>((ref) => monthOf(today()));
String shiftMonth(String month, int delta) {
  final d = dateOf('$month-01');
  return monthOf(day(DateTime(d.year, d.month + delta)));
}

class MonthPicker extends ConsumerWidget {
  const MonthPicker({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final m = ref.watch(selectedMonth);
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: () =>
                ref.read(selectedMonth.notifier).state = shiftMonth(m, -1),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Text(
              DateFormat('MMMM yyyy').format(dateOf('$m-01')),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            onPressed: () =>
                ref.read(selectedMonth.notifier).state = shiftMonth(m, 1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

Widget metric(
  Ledger l,
  String title,
  int value, {
  IconData? icon,
  int? previous,
  bool expense = false,
}) => GlassCard(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 12))),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (expense ? expenseTone : emerald).withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon ?? Icons.trending_up,
              size: 19,
              color: expense ? expenseTone : emerald,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        fmt(l, value, null),
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        maxLines: 2,
      ),
      if (previous != null && !l.hide) ...[
        const SizedBox(height: 7),
        Text(
          previous == 0
              ? 'No prior-month total'
              : '${((value - previous) / previous * 100).abs().round()}% ${value >= previous ? 'more' : 'less'} than last month',
          style: const TextStyle(fontSize: 11),
          maxLines: 2,
        ),
      ],
    ],
  ),
);
Widget incomeExpense(Ledger l, List<Entry> list, {List<Entry>? previous}) =>
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: metric(
            l,
            'Monthly income',
            l.total('Income', list),
            icon: Icons.south_west,
            previous: previous == null ? null : l.total('Income', previous),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: metric(
            l,
            'Monthly expenses',
            l.total('Expense', list),
            icon: Icons.north_east,
            expense: true,
            previous: previous == null ? null : l.total('Expense', previous),
          ),
        ),
      ],
    );
Widget txnTile(BuildContext c, Ledger l, Entry t) => ListTile(
  contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
  leading: tileIcon(
    t.type.toLowerCase(),
    color: Color(l.find('categories', t.category)?.color ?? 0xff087c68),
  ),
  title: Text(
    t.name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(fontWeight: FontWeight.w600),
  ),
  subtitle: Text(
    '${t.date} · ${l.label('accounts', t.account)}${t.type == 'Transfer' ? ' → ${l.label('accounts', t.destination)}' : ' · ${l.label('categories', t.category)}'}',
    maxLines: 2,
  ),
  trailing: Text(
    '${l.hide
        ? ''
        : t.type == 'Expense'
        ? '− '
        : t.type == 'Income'
        ? '+ '
        : ''}${fmt(l, t.amount, t.currency)}',
    style: TextStyle(
      fontWeight: FontWeight.w700,
      color: t.type == 'Expense' ? const Color(0xffb34e68) : null,
    ),
  ),
  onTap: () => transactionDetail(c, l, t),
);
Widget chart(
  BuildContext c,
  Ledger l,
  String month, {
  int periods = 6,
  List<Entry>? filtered,
  String? rangeTitle,
  String? rangeStart,
  String? rangeEnd,
}) {
  // Use calendar bins including periods with no transactions. A short range
  // is daily, longer ranges are monthly/yearly.
  final buckets = <({String start, String end, String label})>[];
  if (rangeStart != null && rangeEnd != null) {
    final first = dateOf(rangeStart),
        last = dateOf(rangeEnd),
        days = last.difference(first).inDays;
    if (days <= 13) {
      for (int i = 0; i <= days; i++) {
        final d = DateTime(first.year, first.month, first.day + i);
        buckets.add((
          start: day(d),
          end: day(d),
          label: DateFormat('d MMM').format(d),
        ));
      }
    } else if (days > 730) {
      for (int y = first.year; y <= last.year; y++) {
        buckets.add((
          start: day(DateTime(y)),
          end: day(DateTime(y, 12, 31)),
          label: y.toString(),
        ));
      }
    } else {
      var d = DateTime(first.year, first.month);
      while (!d.isAfter(last)) {
        buckets.add((
          start: day(d),
          end: day(DateTime(d.year, d.month + 1, 0)),
          label: DateFormat('MMM yy').format(d),
        ));
        d = DateTime(d.year, d.month + 1);
      }
    }
  } else {
    for (int i = periods - 1; i >= 0; i--) {
      final m = shiftMonth(month, -i), d = dateOf('$m-01');
      buckets.add((
        start: day(d),
        end: day(DateTime(d.year, d.month + 1, 0)),
        label: DateFormat('MMM').format(d),
      ));
    }
  }
  final source = filtered ?? l.transactions(currency: l.currency);
  final values = [
    for (final b in buckets)
      [
        l.total(
          'Income',
          source.where(
            (t) =>
                t.date.compareTo(b.start) >= 0 && t.date.compareTo(b.end) <= 0,
          ),
        ),
        l.total(
          'Expense',
          source.where(
            (t) =>
                t.date.compareTo(b.start) >= 0 && t.date.compareTo(b.end) <= 0,
          ),
        ),
      ],
  ];
  final labels = buckets.map((b) => b.label).toList();
  final max = values.expand((e) => e).fold<int>(1, (a, b) => a > b ? a : b);
  return GlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                rangeTitle ?? 'Cash flow',
                style: Theme.of(c).textTheme.titleMedium,
              ),
            ),
            const Text('Income / Expense', style: TextStyle(fontSize: 11)),
          ],
        ),
        const SizedBox(height: 15),
        if (l.hide)
          const Text('Chart hidden for privacy.')
        else if (values.expand((e) => e).every((v) => v == 0))
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: Text('No cash flow for this period.')),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: labels.length > 6
                  ? labels.length * 54
                  : (MediaQuery.sizeOf(c).width - 74)
                        .clamp(230, 550)
                        .toDouble(),
              height: 165,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (int i = 0; i < labels.length; i++)
                    Expanded(
                      child: Semantics(
                        label:
                            '${labels[i]} income ${fmt(l, values[i][0], null)}, expense ${fmt(l, values[i][1], null)}',
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  width: labels.length > 6 ? 9 : 13,
                                  height: 120 * values[i][0] / max,
                                  decoration: BoxDecoration(
                                    color: emerald,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Container(
                                  width: labels.length > 6 ? 9 : 13,
                                  height: 120 * values[i][1] / max,
                                  decoration: BoxDecoration(
                                    color: const Color(0xff8eadd4),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                labels[i],
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

Widget breakdown(BuildContext c, Ledger l, List<Entry> tx) {
  final expenses = tx.where((t) => t.type == 'Expense').toList();
  final sum = l.total('Expense', expenses);
  final groups = <String, int>{};
  for (final t in expenses) {
    groups.update(t.category, (n) => n + t.amount, ifAbsent: () => t.amount);
  }
  final rows = groups.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return GlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Spending breakdown', style: Theme.of(c).textTheme.titleMedium),
        const SizedBox(height: 10),
        const SizedBox(height: 4),
        Text(
          fmt(l, sum, null),
          style: Theme.of(
            c,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (!l.hide && sum > 0)
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: [
                for (final r in rows)
                  Expanded(
                    flex: r.value,
                    child: Container(
                      height: 13,
                      color: Color(
                        l.find('categories', r.key)?.color ?? 0xff087c68,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        if (rows.isEmpty) const Text('No expenses in this period.'),
        for (final r in rows) ...[
          Row(
            children: [
              tileIcon(
                l.find('categories', r.key)?.icon ?? 'tag',
                color: Color(l.find('categories', r.key)?.color ?? 0xff087c68),
              ),
              const SizedBox(width: 9),
              Expanded(child: Text(l.label('categories', r.key))),
              if (!l.hide)
                Text(
                  '${(r.value / sum * 100).round()}%  ',
                  style: Theme.of(c).textTheme.bodySmall,
                ),
              Text(fmt(l, r.value, null)),
            ],
          ),
          const SizedBox(height: 5),
          if (!l.hide)
            LinearProgressIndicator(
              value: r.value / sum,
              minHeight: 7,
              borderRadius: BorderRadius.circular(8),
              color: Color(l.find('categories', r.key)?.color ?? 0xff087c68),
            ),
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}

Widget budgetCard(BuildContext c, Ledger l, Entry b) {
  final used = l.spent(b), ratio = used / b.amount;
  return GlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            tileIcon(l.find('categories', b.category)?.icon ?? 'tag'),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l.label('categories', b.category),
                style: Theme.of(c).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Edit budget',
              onPressed: () => editor(c, 'budgets', entry: b),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        Text('${fmt(l, used, b.currency)} / ${fmt(l, b.amount, b.currency)}'),
        if (!l.hide && ratio >= .8)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              ratio >= 1 ? 'Over budget' : 'Approaching limit',
              style: TextStyle(
                color: ratio >= 1
                    ? expenseTone
                    : Theme.of(c).colorScheme.tertiary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        if (!l.hide) ...[
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: ratio.clamp(0, 1).toDouble(),
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            color: ratio >= 1
                ? Colors.red
                : ratio >= .8
                ? Colors.orange
                : emerald,
          ),
          const SizedBox(height: 8),
          Text(
            '${(ratio * 100).round()}% used · ${fmt(l, (b.amount - used).abs(), b.currency)} ${ratio > 1 ? 'over budget' : 'remaining'}',
          ),
        ],
      ],
    ),
  );
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final l = ref.watch(ledgerProvider).requireValue,
        m = ref.watch(selectedMonth),
        tx = l.transactions(month: m, currency: l.currency);
    final acc = l.items('accounts');
    final total = acc
        .where((a) => a.currency == l.currency)
        .fold(0, (s, a) => s + l.balance(a));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          c,
          l.name.isEmpty
              ? 'Welcome to Kharcha.'
              : 'Good to see you, ${l.name}.',
          'Here’s what’s happening with your money.',
        ),
        const MonthPicker(),
        GlassCard(
          hero: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Total balance',
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                  ),
                  IconButton(
                    tooltip: l.hide ? 'Show balances' : 'Hide balances',
                    onPressed: () =>
                        mutate(c, ref, (x) => x.copy(hide: !x.hide)),
                    icon: Icon(
                      l.hide
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  fmt(l, total, null),
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -1.4,
                  ),
                ),
              ),
              Text(
                '${acc.where((a) => a.currency == l.currency).length} accounts · ${l.currency}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(child: Text('Available funds')),
                  FilledButton.tonal(
                    onPressed: () => c.push('/accounts'),
                    child: const Text('View accounts'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (acc.isEmpty)
          EmptyCard(
            'Create your first account',
            'Add cash, a bank account or digital wallet to start tracking.',
            action: 'Add account',
            onAction: () => editor(c, 'accounts'),
          ),
        incomeExpense(
          l,
          tx,
          previous: l.transactions(
            month: shiftMonth(m, -1),
            currency: l.currency,
          ),
        ),
        section(c, 'Quick actions'),
        Row(
          children: [
            for (final action in [
              ('Expense', Icons.north_east, expenseTone),
              ('Income', Icons.south_west, emerald),
              ('Transfer', Icons.swap_horiz, const Color(0xff497ca2)),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: OutlinedButton(
                    onPressed: () =>
                        editor(c, 'transactions', presetType: action.$1),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 12,
                      ),
                      backgroundColor: Theme.of(
                        c,
                      ).colorScheme.surface.withValues(alpha: .65),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(action.$2, color: action.$3, size: 23),
                        const SizedBox(height: 4),
                        Text(action.$1, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        chart(c, l, m),
        breakdown(c, l, tx),
        section(
          c,
          'Recent transactions',
          action: TextButton(
            onPressed: () => c.go('/activity'),
            child: const Text('View all'),
          ),
        ),
        if (tx.isEmpty)
          EmptyCard(
            'No transactions yet',
            'Record your first income or expense.',
            action: 'Add transaction',
            onAction: () => editor(c, 'transactions'),
          )
        else
          GlassCard(
            child: Column(
              children: [for (final t in tx.take(5)) txnTile(c, l, t)],
            ),
          ),
        section(
          c,
          'Monthly budgets',
          action: TextButton(
            onPressed: () => c.push('/budgets'),
            child: const Text('View all'),
          ),
        ),
        if (!l
            .items('budgets')
            .any((b) => b.period == m && b.currency == l.currency))
          EmptyCard(
            'Plan your monthly spending',
            'Set a category limit and track how much is left.',
            action: 'Create budget',
            onAction: () => editor(c, 'budgets', presetMonth: m),
          ),
        for (final b
            in l
                .items('budgets')
                .where((b) => b.period == m && b.currency == l.currency))
          budgetCard(c, l, b),
      ],
    );
  }
}

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});
  @override
  ConsumerState<ActivityScreen> createState() => _ActivityState();
}

class _ActivityState extends ConsumerState<ActivityScreen> {
  String search = '',
      type = 'All types',
      category = '',
      account = '',
      sort = 'Newest';
  int limit = 50;
  DateTimeRange? dateRange;
  @override
  Widget build(BuildContext c) {
    final l = ref.watch(ledgerProvider).requireValue,
        m = ref.watch(selectedMonth);
    final all = dateRange == null
        ? l.transactions(month: m)
        : l.transactions(
            start: day(dateRange!.start),
            end: day(dateRange!.end),
          );
    final tx = all
        .where(
          (t) =>
              (type == 'All types' || t.type == type) &&
              (category.isEmpty || t.category == category) &&
              (account.isEmpty ||
                  t.account == account ||
                  t.destination == account) &&
              '${t.name} ${t.note}'.toLowerCase().contains(
                search.toLowerCase(),
              ),
        )
        .toList();
    if (sort == 'Oldest') tx.sort((a, b) => a.date.compareTo(b.date));
    if (sort == 'Largest')
      tx.sort(
        (a, b) => a.currency == b.currency
            ? b.amount.compareTo(a.amount)
            : a.currency.compareTo(b.currency),
      );
    Widget filter(
      String label,
      String value,
      Map<String, String> choices,
      ValueChanged<String> onChange,
    ) => Expanded(
      child: DropdownButtonFormField<String>(
        isExpanded: true,
        value: choices.containsKey(value) ? value : choices.keys.first,
        decoration: InputDecoration(
          labelText: label,
          contentPadding: const EdgeInsets.all(9),
        ),
        items: [
          for (final v in choices.entries)
            DropdownMenuItem(
              value: v.key,
              child: Text(
                v.value,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
        ],
        onChanged: (v) => setState(() => onChange(v!)),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          c,
          'Transactions',
          'Every expense, income and transfer in one place.',
        ),
        if (dateRange == null) const MonthPicker(),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final selected = await showDateRangePicker(
                    context: c,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2200),
                    initialDateRange: dateRange,
                  );
                  if (selected != null && mounted)
                    setState(() => dateRange = selected);
                },
                icon: const Icon(Icons.date_range_outlined),
                label: Text(
                  dateRange == null
                      ? 'Custom date range'
                      : '${day(dateRange!.start)} – ${day(dateRange!.end)}',
                ),
              ),
            ),
            if (dateRange != null)
              IconButton(
                tooltip: 'Reset date filter',
                onPressed: () => setState(() => dateRange = null),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => editor(c, 'transactions'),
          icon: const Icon(Icons.add),
          label: const Text('Add transaction'),
        ),
        const SizedBox(height: 12),
        incomeExpense(l, all.where((t) => t.currency == l.currency).toList()),
        GlassCard(
          child: Column(
            children: [
              TextField(
                onChanged: (v) => setState(() => search = v),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search transactions',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  filter('Type', type, {
                    for (final t in [
                      'All types',
                      'Expense',
                      'Income',
                      'Transfer',
                    ])
                      t: t,
                  }, (v) => type = v),
                  const SizedBox(width: 5),
                  filter('Category', category, {
                    '': 'All',
                    for (final t in l.items('categories')) t.id: t.name,
                  }, (v) => category = v),
                  const SizedBox(width: 5),
                  filter('Account', account, {
                    '': 'All',
                    for (final t in l.items('accounts')) t.id: t.name,
                  }, (v) => account = v),
                ],
              ),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => exportCsv(c, l, rows: tx),
                    icon: const Icon(Icons.file_download_outlined),
                    label: const Text('CSV'),
                  ),
                  const Spacer(),
                  DropdownButton<String>(
                    value: sort,
                    items: [
                      for (final s in ['Newest', 'Oldest', 'Largest'])
                        DropdownMenuItem(value: s, child: Text(s)),
                    ],
                    onChanged: (v) => setState(() => sort = v!),
                  ),
                ],
              ),
              if (tx.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No matching transactions.'),
                ),
              for (int i = 0; i < tx.length && i < limit; i++) ...[
                if (i == 0 ||
                    (sort != 'Largest' && tx[i].date != tx[i - 1].date) ||
                    (sort == 'Largest' && tx[i].currency != tx[i - 1].currency))
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        sort == 'Largest'
                            ? tx[i].currency
                            : DateFormat(
                                'EEE, d MMM yyyy',
                              ).format(dateOf(tx[i].date)),
                        style: Theme.of(c).textTheme.labelMedium,
                      ),
                    ),
                  ),
                txnTile(c, l, tx[i]),
              ],
              if (tx.length > limit)
                TextButton(
                  onPressed: () => setState(() => limit += 50),
                  child: const Text('Load more'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ToolScreen extends ConsumerWidget {
  final String kind;
  const ToolScreen(this.kind, {super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final l = ref.watch(ledgerProvider).requireValue,
        m = ref.watch(selectedMonth);
    final titles = {
      'accounts': 'Accounts',
      'budgets': 'Budgets',
      'goals': 'Savings goals',
      'bills': 'Bills & recurring',
      'categories': 'Categories',
    };
    final desc = {
      'accounts': 'Track balances across cash, banks and digital wallets.',
      'budgets': 'Set monthly limits and see where your money goes.',
      'goals': 'Turn future plans into achievable milestones.',
      'bills': 'Never lose track of a payment or subscription.',
      'categories': 'Personalize labels for your transactions.',
    };
    final entries = l
        .items(kind)
        .where((e) => kind != 'budgets' || e.period == m)
        .toList();
    if (kind == 'bills')
      entries.sort(
        (a, b) => a.active == b.active
            ? a.date.compareTo(b.date)
            : (a.active ? -1 : 1),
      );
    if (kind == 'goals')
      entries.sort(
        (a, b) => (l.saved(a) >= a.amount ? 1 : 0).compareTo(
          l.saved(b) >= b.amount ? 1 : 0,
        ),
      );
    final total = entries
        .where((e) => e.currency == l.currency)
        .fold<int>(
          0,
          (s, e) =>
              s +
              (kind == 'accounts'
                  ? l.balance(e)
                  : kind == 'goals'
                  ? l.saved(e)
                  : kind == 'budgets'
                  ? l.spent(e)
                  : e.active
                  ? e.amount
                  : 0),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(c, titles[kind]!, desc[kind]!),
        if (kind == 'budgets') const MonthPicker(),
        FilledButton.icon(
          onPressed: () => editor(c, kind, presetMonth: m),
          icon: const Icon(Icons.add),
          label: Text(
            {
              'accounts': 'Add account',
              'budgets': 'Create budget',
              'goals': 'New goal',
              'bills': 'Add recurring bill',
              'categories': 'Add category',
            }[kind]!,
          ),
        ),
        const SizedBox(height: 13),
        if (kind != 'categories')
          GlassCard(
            hero: kind == 'accounts' || kind == 'goals',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  {
                    'accounts': 'Total available balance',
                    'budgets': 'Monthly budget spending',
                    'goals': 'Total goal contributions',
                    'bills': 'Active recurring payments',
                  }[kind]!,
                ),
                const SizedBox(height: 8),
                big(
                  fmt(l, total, null),
                  color: kind == 'accounts' || kind == 'goals'
                      ? Colors.white
                      : null,
                ),
                Text(
                  '${l.currency} · ${entries.where((e) => e.currency == l.currency).length} records',
                ),
                if (kind == 'accounts')
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      onPressed: () =>
                          editor(c, 'transactions', presetType: 'Transfer'),
                      child: const Text('Transfer money'),
                    ),
                  ),
              ],
            ),
          ),
        if (entries.isEmpty)
          const EmptyCard(
            'Nothing here yet',
            'Create a record to get started.',
          ),
        if (kind == 'categories')
          for (final type in ['Expense', 'Income']) ...[
            section(c, '$type categories'),
            GlassCard(
              child: Column(
                children: [
                  for (final e in entries.where((e) => e.type == type))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: tileIcon(e.icon, color: Color(e.color)),
                      title: Text(e.name),
                      onTap: () => showRecords(c, l, e, 'category'),
                      trailing: IconButton(
                        tooltip: 'Edit category',
                        onPressed: () => editor(c, kind, entry: e),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ),
                ],
              ),
            ),
          ],
        if (kind != 'categories')
          for (final e in entries)
            if (kind == 'budgets')
              budgetCard(c, l, e)
            else
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        tileIcon(
                          kind == 'accounts'
                              ? e.type
                              : kind == 'bills'
                              ? 'bill'
                              : e.icon,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.name,
                                style: Theme.of(c).textTheme.titleMedium,
                              ),
                              Text(
                                kind == 'accounts'
                                    ? e.type
                                    : kind == 'goals'
                                    ? 'Target date: ${e.date}'
                                    : '${e.frequency} · ${e.active ? 'Due ${e.date}' : 'Paused'}',
                                style: Theme.of(c).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit',
                          onPressed: () => editor(c, kind, entry: e),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    big(
                      fmt(
                        l,
                        kind == 'accounts'
                            ? l.balance(e)
                            : kind == 'goals'
                            ? l.saved(e)
                            : e.amount,
                        e.currency,
                      ),
                    ),
                    if (kind == 'accounts')
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => showRecords(c, l, e, 'account'),
                          child: const Text('Transactions'),
                        ),
                      ),
                    if (kind == 'goals') ...[
                      Text('Target: ${fmt(l, e.amount, e.currency)}'),
                      if (e.note.isNotEmpty) Text(e.note),
                      if (l.saved(e) >= e.amount)
                        const Chip(
                          avatar: Icon(Icons.check_circle_outline),
                          label: Text('Completed'),
                        ),
                      if (!l.hide) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (l.saved(e) / e.amount).clamp(0, 1).toDouble(),
                          minHeight: 8,
                        ),
                        Text(
                          '${(100 * l.saved(e) / e.amount).round()}% complete',
                        ),
                      ],
                      Wrap(
                        spacing: 5,
                        children: [
                          TextButton(
                            onPressed: () => contribution(c, ref, e, false),
                            child: const Text('+ Add contribution'),
                          ),
                          TextButton(
                            onPressed: () => contribution(c, ref, e, true),
                            child: const Text('Withdraw'),
                          ),
                          TextButton(
                            onPressed: () => showRecords(c, l, e, 'goal'),
                            child: const Text('History'),
                          ),
                        ],
                      ),
                    ],
                    if (kind == 'bills') ...[
                      if (e.endDate.isNotEmpty)
                        Text(
                          'Ends ${e.endDate}',
                          style: Theme.of(c).textTheme.bodySmall,
                        ),
                      if (e.active && e.date == today())
                        const Chip(label: Text('Due today')),
                      if (e.active && e.date.compareTo(today()) < 0)
                        const Text(
                          'Overdue',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (e.active)
                            FilledButton.tonal(
                              onPressed: () => recordPayment(c, ref, e),
                              child: const Text('Mark paid'),
                            ),
                          TextButton(
                            onPressed: () => showRecords(c, l, e, 'bill'),
                            child: const Text('History'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
      ],
    );
  }
}

Future<void> showRecords(
  BuildContext c,
  Ledger l,
  Entry e,
  String mode,
) => showModalBottomSheet<void>(
  context: c,
  useRootNavigator: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(ctx).height * .64,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(e.name, style: Theme.of(ctx).textTheme.titleLarge),
          if (mode == 'account' || mode == 'category')
            for (final t in l.transactions().where(
              (t) => mode == 'account'
                  ? t.account == e.id || t.destination == e.id
                  : t.category == e.id,
            ))
              txnTile(ctx, l, t),
          if (mode == 'goal')
            for (final a
                in l.items('contributions').where((a) => a.relation == e.id))
              ListTile(
                title: Text(a.amount > 0 ? 'Contribution' : 'Withdrawal'),
                subtitle: Text(a.date),
                trailing: Text(fmt(l, a.amount, a.currency)),
              ),
          if (mode == 'bill')
            for (final a in l.items('payments').where((a) => a.account == e.id))
              ListTile(
                title: Text(a.name),
                subtitle: Text('Paid ${a.date}'),
                trailing: Text(fmt(l, a.amount, a.currency)),
              ),
        ],
      ),
    ),
  ),
);
Future<void> contribution(
  BuildContext c,
  WidgetRef ref,
  Entry e,
  bool withdraw,
) async {
  final ctrl = TextEditingController();
  final v = await showDialog<String>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(withdraw ? 'Withdraw contribution' : 'Add contribution'),
      content: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: 'Amount (${e.currency})'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (v == null || !c.mounted) return;
  await mutate(c, ref, (l) {
    final a = parseAmount(v);
    return l.put(
      'contributions',
      Entry(
        id: uid(),
        name: e.name,
        relation: e.id,
        currency: e.currency,
        amount: withdraw ? -a : a,
        date: today(),
      ),
    );
  });
}

Future<void> recordPayment(BuildContext c, WidgetRef ref, Entry bill) async {
  final selected = await showDatePicker(
    context: c,
    initialDate: dateOf(today()),
    firstDate: DateTime(1900),
    lastDate: DateTime(2200),
  );
  if (selected == null || !c.mounted) return;
  if (await confirm(
        c,
        'Record payment?',
        'This creates an expense and advances the next due date.',
      ) &&
      c.mounted)
    await mutate(
      c,
      ref,
      (l) => l.pay(bill, day(selected)),
      message: 'Payment recorded',
    );
}

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});
  @override
  ConsumerState<InsightsScreen> createState() => _InsightsState();
}

class _InsightsState extends ConsumerState<InsightsScreen> {
  String range = 'Monthly';
  DateTimeRange? custom;
  @override
  Widget build(BuildContext c) {
    final l = ref.watch(ledgerProvider).requireValue,
        m = ref.watch(selectedMonth);
    final end = dateOf(
      day(DateTime(dateOf('$m-01').year, dateOf('$m-01').month + 1, 0)),
    );
    final start = range == 'Weekly'
        ? day(end.subtract(const Duration(days: 6)))
        : range == 'Quarterly'
        ? '${shiftMonth(m, -2)}-01'
        : range == 'Yearly'
        ? '${shiftMonth(m, -11)}-01'
        : '$m-01';
    final tx = l.transactions(
      start: range == 'Custom' && custom != null ? day(custom!.start) : start,
      end: range == 'Custom' && custom != null ? day(custom!.end) : day(end),
      currency: l.currency,
    );
    final inc = l.total('Income', tx), exp = l.total('Expense', tx);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          c,
          'Reports & insights',
          'Understand your spending patterns and cash flow.',
        ),
        const MonthPicker(),
        DropdownButtonFormField<String>(
          value: range,
          decoration: const InputDecoration(labelText: 'Reporting period'),
          items: [
            for (final s in [
              'Weekly',
              'Monthly',
              'Quarterly',
              'Yearly',
              'Custom',
            ])
              DropdownMenuItem(value: s, child: Text(s)),
          ],
          onChanged: (v) async {
            if (v == 'Custom') {
              final selected = await showDateRangePicker(
                context: c,
                firstDate: DateTime(1900),
                lastDate: DateTime(2200),
              );
              if (selected != null && mounted)
                setState(() {
                  custom = selected;
                  range = v!;
                });
            } else {
              setState(() => range = v!);
            }
          },
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => exportCsv(c, l, rows: tx),
          icon: const Icon(Icons.download_outlined),
          label: const Text('Export CSV'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: metric(l, 'Income', inc)),
            const SizedBox(width: 10),
            Expanded(
              child: metric(l, 'Expenses', exp, icon: Icons.trending_down),
            ),
          ],
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Net savings'),
              big(fmt(l, inc - exp, null)),
              if (!l.hide)
                Text(
                  inc == 0
                      ? 'No income in this period'
                      : '${((inc - exp) / inc * 100).round()}% of income retained',
                ),
            ],
          ),
        ),
        chart(
          c,
          l,
          m,
          filtered: tx,
          rangeTitle: 'Cash flow · $range',
          rangeStart: range == 'Custom' && custom != null
              ? day(custom!.start)
              : start,
          rangeEnd: range == 'Custom' && custom != null
              ? day(custom!.end)
              : day(end),
        ),
        balanceTrend(
          c,
          l,
          range == 'Custom' && custom != null ? day(custom!.start) : start,
          range == 'Custom' && custom != null ? day(custom!.end) : day(end),
        ),
        breakdown(c, l, tx),
        section(c, 'Budget performance'),
        for (final b
            in l
                .items('budgets')
                .where(
                  (b) =>
                      b.period.compareTo(
                            monthOf(
                              range == 'Custom' && custom != null
                                  ? day(custom!.start)
                                  : start,
                            ),
                          ) >=
                          0 &&
                      b.period.compareTo(
                            monthOf(
                              range == 'Custom' && custom != null
                                  ? day(custom!.end)
                                  : day(end),
                            ),
                          ) <=
                          0 &&
                      b.currency == l.currency,
                ))
          budgetCard(c, l, b),
      ],
    );
  }
}

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext c) {
    const modules = [
      ('Accounts', '/accounts', Icons.account_balance_wallet_outlined),
      ('Budgets', '/budgets', Icons.pie_chart_outline),
      ('Savings goals', '/goals', Icons.flag_outlined),
      ('Bills & recurring', '/bills', Icons.receipt_long_outlined),
      ('Categories', '/categories', Icons.sell_outlined),
      ('Settings', '/settings', Icons.settings_outlined),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(c, 'More', 'Your money management tools.'),
        for (int i = 0; i < modules.length; i += 2)
          Row(
            children: [
              for (int j = i; j < i + 2; j++) ...[
                if (j > i) const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => c.push(modules[j].$2),
                    child: GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(modules[j].$3, size: 30, color: emerald),
                          const SizedBox(height: 25),
                          Text(
                            modules[j].$1,
                            style: Theme.of(c).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

Future<void> transactionDetail(BuildContext c, Ledger l, Entry t) async {
  await showModalBottomSheet<void>(
    context: c,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: tileIcon(
                t.type.toLowerCase(),
                color: t.type == 'Expense' ? expenseTone : emerald,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t.name,
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              fmt(l, t.amount, t.currency),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 33, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            GlassCard(
              child: Column(
                children: [
                  _detailRow('Type', t.type),
                  _detailRow('Date', t.date),
                  _detailRow('Account', l.label('accounts', t.account)),
                  if (t.type == 'Transfer')
                    _detailRow('To', l.label('accounts', t.destination))
                  else
                    _detailRow('Category', l.label('categories', t.category)),
                  if (t.note.isNotEmpty) _detailRow('Notes', t.note),
                ],
              ),
            ),
            if (t.receipt.isNotEmpty)
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Receipt', style: Theme.of(ctx).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (l.hide)
                      const Text('Receipt hidden for privacy')
                    else
                      Image.memory(
                        base64Decode(t.receipt),
                        height: 170,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            const Text('Preview unavailable'),
                      ),
                    Text(
                      t.receiptName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                editor(c, 'transactions', entry: t);
              },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit transaction'),
            ),
            if (l.paymentLinked(t.id))
              const Text('Linked payment: financial fields are protected.'),
          ],
        ),
      ),
    ),
  );
}

Widget _detailRow(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: Text(label)),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  ),
);

Widget balanceTrend(BuildContext c, Ledger l, String start, String end) {
  final a = l.balanceAt(l.currency, start), b = l.balanceAt(l.currency, end);
  final days = dateOf(end).difference(dateOf(start)).inDays;
  final values = [
    for (int i = 0; i < 6; i++)
      l.balanceAt(
        l.currency,
        day(dateOf(start).add(Duration(days: (days * i / 5).round()))),
      ),
  ];
  final low = values.reduce((x, y) => x < y ? x : y),
      high = values.reduce((x, y) => x > y ? x : y);
  return GlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Account balance trend', style: Theme.of(c).textTheme.titleMedium),
        const SizedBox(height: 10),
        big(fmt(l, b, null)),
        Text(
          'Change: ${fmt(l, b - a, null)}',
          style: Theme.of(c).textTheme.bodySmall,
        ),
        if (!l.hide) ...[
          const SizedBox(height: 16),
          SizedBox(
            height: 100,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final v in values)
                  Expanded(
                    child: Semantics(
                      label: fmt(l, v, null),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        height:
                            15 +
                            85 * (high == low ? 0.5 : (v - low) / (high - low)),
                        decoration: BoxDecoration(
                          color: emerald.withValues(alpha: .72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              Text(start, style: Theme.of(c).textTheme.bodySmall),
              const Spacer(),
              Text(end, style: Theme.of(c).textTheme.bodySmall),
            ],
          ),
        ],
      ],
    ),
  );
}
