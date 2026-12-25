import 'dart:convert';
import 'ledger.dart';

/// Three-way, record-ID merge; deletions are represented by absence from a
/// previously shared base. Conflicting edits and broken relations stop sync.
Ledger mergeWorkspaces(Ledger base, Ledger local, Ledger remote) {
  String canonical(Entry? e) => e == null ? 'null' : jsonEncode(e.toJson());
  final merged = <String, List<Entry>>{};
  for (final kind in kinds) {
    final a = {for (final e in base.items(kind)) e.id: e};
    final b = {for (final e in local.items(kind)) e.id: e};
    final c = {for (final e in remote.items(kind)) e.id: e};
    final ids = {...a.keys, ...b.keys, ...c.keys}.toList()..sort();
    merged[kind] = [];
    for (final id in ids) {
      final aa = canonical(a[id]), bb = canonical(b[id]), cc = canonical(c[id]);
      Entry? chosen;
      if (bb == cc || cc == aa) {
        chosen = b[id];
      } else if (bb == aa) {
        chosen = c[id];
      } else {
        throw FormatException(
          'Conflicting changes to ${b[id]?.name ?? c[id]?.name ?? a[id]?.name ?? kind}. Choose a version in Cloud settings.',
        );
      }
      if (chosen != null) merged[kind]!.add(chosen);
    }
  }
  // Financial records are shared; preferences remain device-local.
  final result = local.copy(
    data: merged,
    started: local.started || remote.started,
  );
  result.validate();
  return result;
}

String financialFingerprint(Ledger l) {
  final records = <String, Object>{};
  for (final k in kinds) {
    final sorted = l.items(k).toList()..sort((a, b) => a.id.compareTo(b.id));
    records[k] = sorted.map((e) => e.toJson()).toList();
  }
  return jsonEncode(records);
}
