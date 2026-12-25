import 'dart:io';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'repository.dart';
import 'sqlite_repository.dart';

Future<LedgerRepository> openRepository() async {
  final dir = await getApplicationSupportDirectory();
  await dir.create(recursive: true);
  return LocalDatabase(
    NativeDatabase.createInBackground(File(p.join(dir.path, 'kharcha.sqlite'))),
  );
}
