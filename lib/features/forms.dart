import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import '../app/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ledger.dart';
import '../core/store.dart';

Future<bool> confirm(
  BuildContext context,
  String title,
  String message,
) async =>
    await showAdaptiveDialog<bool>(
      context: context,
      builder: (c) => AlertDialog.adaptive(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ??
    false;
void notice(BuildContext c, String s) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(s)));
}

Future<void> mutate(
  BuildContext context,
  WidgetRef ref,
  Ledger Function(Ledger) action, {
  String message = 'Changes saved',
}) async {
  try {
    await ref.read(ledgerProvider.notifier).change(action);
    if (context.mounted) notice(context, message);
  } catch (e) {
    if (context.mounted)
      notice(
        context,
        e is FormatException
            ? e.message
            : 'Unable to save. Your existing data is unchanged.',
      );
  }
}

Future<void> editor(
  BuildContext c,
  String kind, {
  Entry? entry,
  String? presetType,
  String? presetAccount,
  String? presetMonth,
}) => showModalBottomSheet<void>(
  context: c,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: Theme.of(c).colorScheme.surface,
  builder: (c) => EntryEditor(
    kind: kind,
    entry: entry,
    presetType: presetType,
    presetAccount: presetAccount,
    presetMonth: presetMonth,
  ),
);

class EntryEditor extends ConsumerStatefulWidget {
  final String kind;
  final Entry? entry;
  final String? presetType, presetAccount, presetMonth;
  const EntryEditor({
    super.key,
    required this.kind,
    this.entry,
    this.presetType,
    this.presetAccount,
    this.presetMonth,
  });
  @override
  ConsumerState<EntryEditor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<EntryEditor> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController name, amount, note;
  late String type,
      currency,
      account,
      category,
      destination,
      date,
      frequency,
      period,
      icon;
  late bool active, remind;
  late String receipt, receiptName, endDate;
  late int color;
  bool busy = false;
  String? error;
  String get kind => widget.kind;
  Entry? get e => widget.entry;
  @override
  void initState() {
    super.initState();
    final l = ref.read(ledgerProvider).requireValue;
    name = TextEditingController(text: e?.name ?? '');
    amount = TextEditingController(
      text: e == null ? '' : amountInput(e!.amount),
    );
    note = TextEditingController(text: e?.note ?? '');
    type =
        e?.type ??
        widget.presetType ??
        (kind == 'accounts' ? 'Cash' : 'Expense');
    currency = e?.currency ?? l.currency;
    account = e?.account ?? widget.presetAccount ?? '';
    category = e?.category ?? '';
    destination = e?.destination ?? '';
    date =
        e?.date ??
        (kind == 'goals'
            ? day(dateOf(today()).add(const Duration(days: 90)))
            : today());
    frequency = e?.frequency ?? 'Monthly';
    period = e?.period ?? widget.presetMonth ?? monthOf(today());
    icon = e?.icon ?? (kind == 'goals' ? 'goal' : 'tag');
    active = e?.active ?? true;
    remind = e?.remind ?? true;
    receipt = e?.receipt ?? '';
    receiptName = e?.receiptName ?? '';
    endDate = e?.endDate ?? '';
    color = e?.color ?? 0xff087c68;
  }

  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  Widget field(
    String label,
    TextEditingController controller, {
    bool numeric = false,
    bool required = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label),
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : TextInputType.text,
      validator: (v) {
        if (required && (v ?? '').trim().isEmpty) return 'Required';
        if (numeric) {
          try {
            final n = parseAmount(v ?? '', signed: kind == 'accounts');
            if (kind != 'accounts' && n <= 0)
              return 'Enter an amount above zero';
          } on FormatException catch (e) {
            return e.message;
          }
        }
        return null;
      },
    ),
  );
  Widget dropdown(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> onChange,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      value: options.containsKey(value) ? value : null,
      decoration: InputDecoration(labelText: label),
      isExpanded: true,
      items: [
        for (final a in options.entries)
          DropdownMenuItem(
            value: a.key,
            child: Text(a.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        if (v != null) setState(() => onChange(v));
      },
      validator: (v) => v == null ? 'Choose an option' : null,
    ),
  );
  Map<String, String> opts(List<String> values) => {
    for (final v in values) v: v,
  };
  Widget chooseDate(String label, String value, ValueChanged<String> change) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: OutlinedButton.icon(
          onPressed: () async {
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
              DateTime choice = dateOf(value);
              final picked = await showCupertinoModalPopup<DateTime>(
                context: context,
                builder: (ctx) => Container(
                  height: 320,
                  color: Theme.of(ctx).colorScheme.surface,
                  child: SafeArea(
                    child: Column(
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: CupertinoButton(
                            onPressed: () => Navigator.pop(ctx, choice),
                            child: const Text('Done'),
                          ),
                        ),
                        Expanded(
                          child: CupertinoDatePicker(
                            mode: CupertinoDatePickerMode.date,
                            initialDateTime: choice,
                            minimumDate: DateTime(1900),
                            maximumDate: DateTime(2200),
                            onDateTimeChanged: (d) => choice = d,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
              if (picked != null && mounted)
                setState(() => change(day(picked)));
              return;
            }
            final d = await showDatePicker(
              context: context,
              initialDate: dateOf(value),
              firstDate: DateTime(1900),
              lastDate: DateTime(2200),
            );
            if (d != null && mounted) setState(() => change(day(d)));
          },
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text('$label: $value'),
        ),
      );
  @override
  Widget build(BuildContext context) {
    final l = ref.watch(ledgerProvider).requireValue;
    final title = {
      'accounts': 'account',
      'categories': 'category',
      'transactions': 'transaction',
      'budgets': 'budget',
      'goals': 'savings goal',
      'bills': 'recurring bill',
    }[kind]!;
    final linked =
        kind == 'transactions' && e != null && l.paymentLinked(e!.id);
    final accounts = l.items('accounts');
    if ((kind == 'transactions' || kind == 'bills') &&
        !accounts.any((a) => a.id == account) &&
        accounts.isNotEmpty) {
      account = accounts.first.id;
    }
    if (kind == 'transactions' || kind == 'bills') {
      currency = l.find('accounts', account)?.currency ?? currency;
    }
    final cats = l
        .items('categories')
        .where((c) => c.type == (kind == 'transactions' ? type : 'Expense'))
        .toList();
    if (!cats.any((c) => c.id == category)) {
      category = cats.firstOrNull?.id ?? '';
    }
    final isTransfer = kind == 'transactions' && type == 'Transfer';
    final canSave =
        !linked &&
        (!(kind == 'transactions' || kind == 'bills') || accounts.isNotEmpty);
    final names = kind != 'budgets';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Form(
          key: _key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${e == null ? 'New' : 'Edit'} $title',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (linked)
                const Text(
                  'Recorded bill payments are protected from edit and delete to preserve payment history.',
                ),
              if (linked)
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          if (!await confirm(
                            context,
                            'Reverse bill payment?',
                            'This removes the recorded expense and restores the latest due date. Previous payments remain unchanged.',
                          ))
                            return;
                          if (!mounted) return;
                          setState(() => busy = true);
                          try {
                            await ref
                                .read(ledgerProvider.notifier)
                                .change((l) => l.reversePayment(e!.id));
                            if (context.mounted) Navigator.pop(context);
                          } on FormatException catch (ex) {
                            if (mounted) setState(() => error = ex.message);
                          } catch (_) {
                            if (mounted)
                              setState(
                                () => error = 'Unable to reverse payment.',
                              );
                          } finally {
                            if (mounted) setState(() => busy = false);
                          }
                        },
                  icon: const Icon(Icons.undo),
                  label: const Text('Reverse payment'),
                ),
              if (kind == 'transactions') ...[
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'Expense', label: Text('Expense')),
                    ButtonSegment(value: 'Income', label: Text('Income')),
                    ButtonSegment(value: 'Transfer', label: Text('Transfer')),
                  ],
                  selected: {type},
                  onSelectionChanged: (v) => setState(() => type = v.first),
                ),
                const SizedBox(height: 15),
              ],
              if (kind == 'transactions') ...[
                Text(
                  'AMOUNT • $currency',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: amount,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    hintText: '0.00',
                    prefixIcon: Icon(Icons.payments_outlined),
                  ),
                  validator: (v) {
                    try {
                      if (parseAmount(v ?? '') <= 0)
                        return 'Enter a positive amount';
                    } on FormatException catch (e) {
                      return e.message;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
              ],
              if (names)
                field(
                  kind == 'transactions' ? 'Transaction name' : 'Name',
                  name,
                ),
              if (kind == 'accounts')
                dropdown(
                  'Account type',
                  type,
                  opts([
                    'Cash',
                    'Bank account',
                    'Savings account',
                    'Digital wallet',
                    'Other',
                  ]),
                  (v) => type = v,
                ),
              if (kind == 'categories') ...[
                dropdown(
                  'Category type',
                  type,
                  opts(['Expense', 'Income']),
                  (v) => type = v,
                ),
                dropdown(
                  'Icon',
                  icon,
                  opts([
                    'tag',
                    'food',
                    'transport',
                    'home',
                    'shopping',
                    'health',
                    'education',
                    'travel',
                    'income',
                    'wallet',
                  ]),
                  (v) => icon = v,
                ),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final c in [
                      0xff087c68,
                      0xff497ca2,
                      0xffa86e38,
                      0xffa45d91,
                      0xff7255b5,
                      0xffc05a59,
                    ])
                      ChoiceChip(
                        label: Icon(Icons.circle, color: Color(c)),
                        selected: color == c,
                        onSelected: (_) => setState(() => color = c),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              if (kind != 'categories' && kind != 'transactions')
                field(
                  kind == 'accounts'
                      ? 'Opening balance ($currency)'
                      : kind == 'budgets'
                      ? 'Monthly limit ($currency)'
                      : kind == 'goals'
                      ? 'Target amount ($currency)'
                      : 'Amount ($currency)',
                  amount,
                  numeric: true,
                ),
              if (kind == 'accounts' || kind == 'budgets' || kind == 'goals')
                dropdown(
                  'Currency',
                  currency,
                  opts(currencies),
                  (v) => currency = v,
                ),
              if (kind == 'transactions' || kind == 'bills') ...[
                if (accounts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(10),
                    child: Text('Create an account in More → Accounts first.'),
                  ),
                dropdown(
                  isTransfer ? 'From account' : 'Account',
                  account,
                  {for (final a in accounts) a.id: '${a.name} · ${a.currency}'},
                  (v) {
                    account = v;
                    destination = '';
                  },
                ),
                if (isTransfer)
                  dropdown('To account', destination, {
                    for (final a in accounts.where(
                      (a) => a.id != account && a.currency == currency,
                    ))
                      a.id: a.name,
                  }, (v) => destination = v),
              ],
              if ((kind == 'transactions' && !isTransfer) ||
                  kind == 'budgets' ||
                  kind == 'bills')
                dropdown('Category', category, {
                  for (final c in cats) c.id: c.name,
                }, (v) => category = v),
              if (kind == 'transactions' || kind == 'goals' || kind == 'bills')
                chooseDate(
                  kind == 'goals'
                      ? 'Target date'
                      : kind == 'bills'
                      ? 'Next due'
                      : 'Date',
                  date,
                  (v) => date = v,
                ),
              if (kind == 'budgets')
                chooseDate(
                  'Budget month',
                  '${period}-01',
                  (v) => period = monthOf(v),
                ),
              if (kind == 'goals')
                dropdown(
                  'Goal icon',
                  icon,
                  opts([
                    'goal',
                    'emergency',
                    'travel',
                    'education',
                    'car',
                    'house',
                    'gift',
                  ]),
                  (v) => icon = v,
                ),
              if (kind == 'bills') ...[
                dropdown(
                  'Frequency',
                  frequency,
                  opts(frequencies),
                  (v) => frequency = v,
                ),
                chooseDate(
                  'Optional end date',
                  endDate.isEmpty ? date : endDate,
                  (v) => endDate = v,
                ),
                if (endDate.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => endDate = ''),
                    child: const Text('Remove end date'),
                  ),
                SwitchListTile(
                  title: const Text('Bill reminder'),
                  subtitle: const Text('Remind on the next due date'),
                  value: remind,
                  onChanged: (v) => setState(() => remind = v),
                ),
                SwitchListTile(
                  title: const Text('Active'),
                  value: active,
                  onChanged: (v) => setState(() => active = v),
                ),
              ],
              if (kind == 'transactions' || kind == 'goals' || kind == 'bills')
                field('Notes (optional)', note, required: false),
              if (kind == 'transactions' && !isTransfer && !linked) ...[
                const SizedBox(height: 4),
                if (receipt.isNotEmpty)
                  GlassCard(
                    child: Column(
                      children: [
                        if (!l.hide)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              base64Decode(receipt),
                              height: 110,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const Text('Image preview unavailable'),
                            ),
                          ),
                        Row(
                          children: [
                            const Icon(Icons.attachment),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                receiptName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove receipt',
                              onPressed: () => setState(() {
                                receipt = '';
                                receiptName = '';
                              }),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          try {
                            final f = await FilePicker.platform.pickFiles(
                              type: FileType.image,
                              withData: true,
                            );
                            if (f == null || !mounted) return;
                            final x = f.files.single;
                            if (x.size > 1024 * 1024 ||
                                x.bytes == null ||
                                !isReceiptImage(x.bytes!))
                              throw const FormatException(
                                'Select a JPG, PNG or WebP image up to 1 MB.',
                              );
                            setState(() {
                              receipt = base64Encode(x.bytes!);
                              receiptName = x.name;
                              error = null;
                            });
                          } catch (e) {
                            if (mounted)
                              setState(
                                () => error = e is FormatException
                                    ? e.message
                                    : 'Unable to read receipt.',
                              );
                          }
                        },
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(
                    receipt.isEmpty
                        ? 'Attach receipt (optional)'
                        : 'Replace receipt',
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (e != null && !linked)
                    TextButton.icon(
                      onPressed: busy
                          ? null
                          : () async {
                              if (!await confirm(
                                context,
                                'Delete $title?',
                                'This action cannot be undone. Referenced records are protected.',
                              ))
                                return;
                              setState(() => busy = true);
                              try {
                                await ref.read(ledgerProvider.notifier).change((
                                  l,
                                ) {
                                  if (kind == 'transactions' &&
                                      l.paymentLinked(e!.id))
                                    throw const FormatException(
                                      'Payment history is protected.',
                                    );
                                  if (kind == 'bills' &&
                                      l
                                          .items('payments')
                                          .any((p) => p.account == e!.id)) {
                                    return l.put(
                                      'bills',
                                      e!.withChanges({'active': false}),
                                    );
                                  }
                                  var n = l.remove(kind, e!.id);
                                  if (kind == 'goals')
                                    for (final c
                                        in l
                                            .items('contributions')
                                            .where(
                                              (c) => c.relation == e!.id,
                                            )) {
                                      n = n.remove('contributions', c.id);
                                    }
                                  return n;
                                });
                                if (context.mounted) Navigator.pop(context);
                              } catch (err) {
                                if (mounted)
                                  setState(
                                    () => error = err is FormatException
                                        ? err.message
                                        : 'Cannot delete.',
                                  );
                              } finally {
                                if (mounted) setState(() => busy = false);
                              }
                            },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: busy || !canSave
                        ? null
                        : () async {
                            if (!_key.currentState!.validate()) return;
                            setState(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              final a = kind == 'categories'
                                  ? 0
                                  : parseAmount(
                                      amount.text,
                                      signed: kind == 'accounts',
                                    );
                              final item = Entry(
                                id: e?.id ?? uid(),
                                name: kind == 'budgets'
                                    ? l.label('categories', category)
                                    : name.text.trim(),
                                type:
                                    [
                                      'accounts',
                                      'categories',
                                      'transactions',
                                    ].contains(kind)
                                    ? type
                                    : '',
                                currency: currency,
                                amount: a,
                                account:
                                    ['transactions', 'bills'].contains(kind)
                                    ? account
                                    : '',
                                category:
                                    [
                                          'transactions',
                                          'budgets',
                                          'bills',
                                        ].contains(kind) &&
                                        !isTransfer
                                    ? category
                                    : '',
                                destination: isTransfer ? destination : '',
                                date:
                                    [
                                      'transactions',
                                      'goals',
                                      'bills',
                                    ].contains(kind)
                                    ? date
                                    : '',
                                note: note.text,
                                frequency: kind == 'bills' ? frequency : '',
                                period: kind == 'bills'
                                    ? (e != null && e!.date == date
                                          ? e!.period
                                          : date)
                                    : kind == 'budgets'
                                    ? period
                                    : '',
                                icon: icon,
                                color: color,
                                active: active,
                                remind: remind,
                                receipt: isTransfer ? '' : receipt,
                                receiptName: isTransfer ? '' : receiptName,
                                endDate: endDate,
                              );
                              await ref
                                  .read(ledgerProvider.notifier)
                                  .change((l) => l.put(kind, item));
                              if (context.mounted) {
                                Navigator.pop(context);
                              }
                            } catch (err) {
                              if (mounted)
                                setState(
                                  () => error = err is FormatException
                                      ? err.message
                                      : 'Unable to save.',
                                );
                            } finally {
                              if (mounted) setState(() => busy = false);
                            }
                          },
                    child: Text(
                      busy
                          ? 'Saving…'
                          : e == null
                          ? 'Create $title'
                          : 'Save changes',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
