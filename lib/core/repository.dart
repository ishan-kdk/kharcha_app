import 'ledger.dart';

abstract interface class LedgerRepository {
  Future<Ledger> load(String workspace);
  Future<void> save(String workspace, Ledger ledger);
  Future<void> close();
}
