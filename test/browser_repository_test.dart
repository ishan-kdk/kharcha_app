import 'package:flutter_test/flutter_test.dart';
import 'package:kharcha/core/database_web.dart';
import 'package:kharcha/core/ledger.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Browser storage saves and reloads independent workspaces', () async {
    SharedPreferences.setMockInitialValues({});
    final store = BrowserRepository(await SharedPreferences.getInstance());
    final ledger = Ledger.empty().copy(started: true, name: 'Browser user');
    await store.save('guest', ledger);
    expect((await store.load('guest')).name, 'Browser user');
    expect((await store.load('guest')).started, true);
    expect((await store.load('other')).started, false);
    await store.close();
  });
}
