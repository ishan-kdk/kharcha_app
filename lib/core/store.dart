import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'ledger.dart';
import 'repository.dart';
import 'cloud.dart';
import 'sync_merge.dart';
import 'device_services.dart';
import 'database_native.dart'
    if (dart.library.js_interop) 'database_web.dart'
    as platform;

final databaseProvider = FutureProvider<LedgerRepository>((ref) async {
  final db = await platform.openRepository();
  ref.onDispose(db.close);
  return db;
});
final workspaceProvider = StateProvider<String>(
  (ref) => cloudConfigured ? cloud.auth.currentUser?.id ?? 'guest' : 'guest',
);
final passwordRecoveryProvider = StateProvider<bool>((ref) => false);
final syncStatusProvider = StateProvider<String>((ref) => 'Local only');
final deviceLockProvider = FutureProvider<bool>((ref) => lockEnabled());
final ledgerProvider = AsyncNotifierProvider<LedgerController, Ledger>(
  LedgerController.new,
);

class LedgerController extends AsyncNotifier<Ledger> {
  bool _busy = false, _syncing = false;
  Timer? _debounce, _retry;
  bool _active = true;
  @override
  Future<Ledger> build() async {
    final workspace = ref.watch(workspaceProvider);
    final db = await ref.watch(databaseProvider.future);
    _active = true;
    _debounce?.cancel();
    _retry?.cancel();
    ref.onDispose(() {
      _active = false;
      _debounce?.cancel();
      _retry?.cancel();
    });
    if (workspace != 'guest' && workspace != 'demo' && cloudConfigured) {
      _retry = Timer.periodic(
        const Duration(seconds: 35),
        (_) => unawaited(syncNow()),
      );
      _debounce = Timer(const Duration(seconds: 3), () => unawaited(syncNow()));
    }
    final l = await db.load(workspace);
    if (workspace != 'demo') unawaited(scheduleReminders(l));
    return l;
  }

  void _queueSync() {
    if (!cloudConfigured ||
        ref.read(workspaceProvider) == 'guest' ||
        ref.read(workspaceProvider) == 'demo')
      return;
    ref.read(syncStatusProvider.notifier).state = 'Changes queued';
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), () => unawaited(syncNow()));
  }

  bool _same(String workspace) =>
      _active &&
      ref.read(workspaceProvider) == workspace &&
      cloudConfigured &&
      cloud.auth.currentUser?.id == workspace;
  void _status(String workspace, String value) {
    if (_same(workspace)) ref.read(syncStatusProvider.notifier).state = value;
  }

  Future<void> change(Ledger Function(Ledger) transform) async {
    if (_busy) throw const FormatException('Saving in progress. Try again.');
    _busy = true;
    try {
      final workspace = ref.read(workspaceProvider);
      final existing = state.requireValue;
      final next = transform(existing);
      next.validate();
      await (await ref.read(databaseProvider.future)).save(workspace, next);
      if (_active && ref.read(workspaceProvider) == workspace) {
        state = AsyncData(next);
        if (workspace != 'demo') unawaited(scheduleReminders(next));
        _queueSync();
      }
    } finally {
      _busy = false;
    }
  }

  /// Local-first, revision-guarded snapshot synchronization.
  /// Baseline is persisted as an isolated local workspace; it is a durable
  /// outbox equivalent, allowing record updates and deletions to be retried.
  Future<void> syncNow() async {
    if (_syncing || _busy || !cloudConfigured || !state.hasValue || !_active)
      return;
    final workspace = ref.read(workspaceProvider);
    if (!_same(workspace)) return;
    _syncing = true;
    _status(workspace, 'Syncing…');
    try {
      final db = await ref.read(databaseProvider.future);
      final remoteRow = await cloudSnapshot().timeout(
        const Duration(seconds: 12),
      );
      if (!_same(workspace)) return;
      final local = state.requireValue;
      final base = await db.load('sync-base:$workspace');
      if (!_same(workspace)) return;
      final remote = remoteRow == null
          ? null
          : Ledger.fromJson(
              Map<String, dynamic>.from(remoteRow['payload'] as Map),
            );
      Ledger chosen;
      if (remote == null) {
        if (!local.started) {
          _status(workspace, 'Waiting for setup');
          return;
        }
        chosen = local;
      } else if (!local.started) {
        chosen = remote;
      } else if (financialFingerprint(local) == financialFingerprint(remote)) {
        chosen = local;
      } else if (base.started) {
        chosen = mergeWorkspaces(base, local, remote);
      } else {
        throw const FormatException(
          'Local and cloud both have records. Review the versions in Cloud settings before syncing.',
        );
      }
      if (remote == null ||
          financialFingerprint(chosen) != financialFingerprint(remote)) {
        await cloudUpload(
          chosen,
          remoteRow?['revision'] as int? ?? 0,
        ).timeout(const Duration(seconds: 12));
      }
      if (!_same(workspace) || _busy) return;
      _busy = true;
      try {
        final latest = state.requireValue;
        final result =
            financialFingerprint(latest) == financialFingerprint(local)
            ? chosen.copy(
                name: latest.name.isEmpty ? chosen.name : latest.name,
                theme: latest.theme,
                currency: latest.currency,
                hide: latest.hide,
                reminders: latest.reminders,
              )
            : mergeWorkspaces(local, latest, chosen);
        await db.save(workspace, result);
        await db.save('sync-base:$workspace', chosen);
        if (_same(workspace)) {
          state = AsyncData(result);
          unawaited(scheduleReminders(result));
          _status(workspace, 'Synced');
          if (financialFingerprint(result) != financialFingerprint(chosen))
            _queueSync();
        }
      } finally {
        _busy = false;
      }
    } on FormatException catch (e) {
      _status(workspace, 'Conflict: ${e.message}');
    } catch (_) {
      _status(workspace, 'Pending · retrying when online');
    } finally {
      _syncing = false;
    }
  }
}
