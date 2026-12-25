import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'ledger.dart';
import 'repository.dart';

Future<LedgerRepository> openRepository() async =>
    BrowserRepository(await SharedPreferences.getInstance());

/// Browser-only preview storage. Each workspace is an independent JSON value.
/// It persists in this browser origin, not in native SQLite.
class BrowserRepository implements LedgerRepository {
  BrowserRepository(this._prefs);
  final SharedPreferences _prefs;

  String _key(String workspace) => 'kharcha.workspace.v1.$workspace';

  @override
  Future<Ledger> load(String workspace) async {
    await _prefs.reload();
    final value = _prefs.getString(_key(workspace));
    if (value == null) return Ledger.empty();
    return Ledger.fromJson(Map<String, dynamic>.from(jsonDecode(value) as Map));
  }

  @override
  Future<void> save(String workspace, Ledger ledger) async {
    ledger.validate();
    if (!await _prefs.setString(_key(workspace), ledger.encode())) {
      throw const FormatException('Browser storage could not be saved.');
    }
  }

  @override
  Future<void> close() async {}
}
