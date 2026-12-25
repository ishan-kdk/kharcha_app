import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'ledger.dart';

const _channel = MethodChannel('com.kharcha.app/device');
const _storage = FlutterSecureStorage();
const _lockKey = 'kharcha.device.lock';
bool deviceAuthInProgress = false;
bool get nativeDevice =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<bool> lockEnabled() async {
  if (!nativeDevice) return false;
  try {
    return await _storage.read(key: _lockKey) == '1';
  } catch (_) {
    return false;
  }
}

Future<bool> authenticateDevice() async {
  if (!nativeDevice) return false;
  deviceAuthInProgress = true;
  try {
    return await _channel.invokeMethod<bool>('authenticate') ?? false;
  } catch (_) {
    return false;
  } finally {
    deviceAuthInProgress = false;
  }
}

Future<bool> setDeviceLock(bool enabled) async {
  if (!nativeDevice || !await authenticateDevice()) return false;
  try {
    if (enabled) {
      await _storage.write(key: _lockKey, value: '1');
    } else {
      await _storage.delete(key: _lockKey);
    }
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> requestNotificationPermission() async {
  if (!nativeDevice) return false;
  try {
    return await _channel.invokeMethod<bool>('requestNotifications') ?? false;
  } catch (_) {
    return false;
  }
}

/// Only generic private notification text leaves the Flutter ledger.
Future<void> scheduleReminders(Ledger l) async {
  if (!nativeDevice) return;
  final due = <Map<String, Object>>[];
  if (l.reminders) {
    final now = DateTime.now();
    for (final bill in l.items('bills').where((e) => e.active && e.remind)) {
      final date = dateOf(bill.date);
      var when = DateTime(date.year, date.month, date.day, 9);
      if (when.isBefore(now)) when = now.add(const Duration(minutes: 1));
      due.add({
        'id': bill.id,
        'time': when.millisecondsSinceEpoch,
        'type': 'bill',
      });
    }
    if (l
        .items('budgets')
        .any(
          (b) => b.period == monthOf(today()) && l.spent(b) >= b.amount * .8,
        )) {
      final next = DateTime(now.year, now.month, now.day + 1, 9);
      due.add({
        'id': 'budget-warning',
        'time': next.millisecondsSinceEpoch,
        'type': 'budget',
      });
    }
    for (final g
        in l
            .items('goals')
            .where(
              (e) => l.saved(e) < e.amount && e.date.compareTo(today()) >= 0,
            )) {
      final d = dateOf(g.date).subtract(const Duration(days: 1));
      final when = DateTime(d.year, d.month, d.day, 9);
      if (when.isAfter(now))
        due.add({
          'id': g.id,
          'time': when.millisecondsSinceEpoch,
          'type': 'goal',
        });
    }
  }
  try {
    await _channel.invokeMethod('scheduleReminders', due.take(48).toList());
  } catch (_) {}
}
