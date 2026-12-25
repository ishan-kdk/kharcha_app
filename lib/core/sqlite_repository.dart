import 'dart:convert';
import 'package:drift/drift.dart';
import 'ledger.dart';
import 'repository.dart';

class LocalDatabase extends GeneratedDatabase implements LedgerRepository {
  LocalDatabase(QueryExecutor executor) : super(executor);
  @override
  int get schemaVersion => 1;
  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await customStatement(
        'CREATE TABLE profile (workspace TEXT PRIMARY KEY, data TEXT NOT NULL)',
      );
      for (final k in kinds) {
        await customStatement(
          'CREATE TABLE $k (workspace TEXT NOT NULL, id TEXT NOT NULL, currency TEXT NOT NULL, amount INTEGER NOT NULL, date TEXT NOT NULL, account TEXT NOT NULL, category TEXT NOT NULL, relation TEXT NOT NULL, data TEXT NOT NULL, PRIMARY KEY(workspace,id))',
        );
        await customStatement('CREATE INDEX ${k}_date ON $k(workspace,date)');
      }
    },
  );
  @override
  Future<Ledger> load(String workspace) async {
    final profile = await customSelect(
      'SELECT data FROM profile WHERE workspace=?',
      variables: [Variable.withString(workspace)],
    ).getSingleOrNull();
    if (profile == null) return Ledger.empty();
    final records = <String, dynamic>{};
    for (final k in kinds) {
      final rows = await customSelect(
        'SELECT data FROM $k WHERE workspace=?',
        variables: [Variable.withString(workspace)],
      ).get();
      records[k] = rows.map((e) => jsonDecode(e.read<String>('data'))).toList();
    }
    return Ledger.fromJson({
      'version': 1,
      'profile': jsonDecode(profile.read<String>('data')),
      'records': records,
    });
  }

  @override
  Future<void> save(String workspace, Ledger ledger) async {
    ledger.validate();
    await transaction(() async {
      await customStatement('INSERT OR REPLACE INTO profile VALUES (?,?)', [
        workspace,
        jsonEncode(ledger.toJson()['profile']),
      ]);
      for (final k in kinds) {
        final old = await customSelect(
          'SELECT id,data FROM $k WHERE workspace=?',
          variables: [Variable.withString(workspace)],
        ).get();
        final existing = {
          for (final row in old)
            row.read<String>('id'): row.read<String>('data'),
        };
        for (final e in ledger.items(k)) {
          final payload = jsonEncode(e.toJson());
          final previous = existing.remove(e.id);
          if (previous == payload) continue;
          await customStatement(
            'INSERT OR REPLACE INTO $k VALUES (?,?,?,?,?,?,?,?,?)',
            [
              workspace,
              e.id,
              e.currency,
              e.amount,
              e.date,
              e.account,
              e.category,
              e.relation,
              payload,
            ],
          );
        }
        for (final id in existing.keys) {
          await customStatement('DELETE FROM $k WHERE workspace=? AND id=?', [
            workspace,
            id,
          ]);
        }
      }
    });
  }
}
