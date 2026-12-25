import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/ledger.dart';
import '../core/store.dart';
import '../core/cloud.dart';
import '../core/device_services.dart';
import 'package:go_router/go_router.dart';
import '../app/design.dart';
import '../app/appearance.dart';
import 'forms.dart';

Future<void> shareFile(BuildContext c, String filename, String content) async {
  try {
    final box = c.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(content)),
            mimeType: filename.endsWith('.csv')
                ? 'text/csv'
                : 'application/json',
            name: filename,
          ),
        ],
        fileNameOverrides: [filename],
        sharePositionOrigin: box == null
            ? const Rect.fromLTWH(0, 0, 1, 1)
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } catch (e) {
    if (c.mounted) notice(c, 'Unable to share file.');
  }
}

Future<void> exportCsv(
  BuildContext c,
  Ledger l, {
  Iterable<Entry>? rows,
}) async {
  if (await confirm(
        c,
        'Export transactions?',
        'CSV contains unmasked financial records. Only share it with trusted recipients.',
      ) &&
      c.mounted)
    await shareFile(c, 'kharcha-transactions.csv', l.csv(rows: rows));
}

Future<void> backup(BuildContext c, Ledger l) async {
  if (await confirm(
        c,
        'Create backup?',
        'The JSON backup is not encrypted. Store it securely.',
      ) &&
      c.mounted)
    await shareFile(c, 'kharcha-backup.json', l.encode());
}

Future<void> restore(BuildContext c, WidgetRef ref) async {
  try {
    final files = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (files == null || !c.mounted) return;
    final file = files.files.single;
    if (file.size > 20 * 1024 * 1024)
      throw const FormatException('Backup exceeds 20 MB.');
    final bytes = file.bytes;
    if (bytes == null) throw const FormatException('Backup could not be read.');
    final candidate = Ledger.fromJson(
      Map<String, dynamic>.from(jsonDecode(utf8.decode(bytes)) as Map),
    );
    if (!c.mounted) return;
    if (!await confirm(
      c,
      'Replace local records?',
      'Restore ${candidate.items('transactions').length} transactions and related financial records. Export your current workspace first if needed.',
    ))
      return;
    if (c.mounted)
      await mutate(c, ref, (_) => candidate, message: 'Backup restored');
  } catch (e) {
    if (c.mounted)
      notice(
        c,
        'Invalid or unsupported backup. Existing records are unchanged.',
      );
  }
}

Future<void> notifications(BuildContext c, Ledger l) async {
  final due = l
      .items('bills')
      .where(
        (b) =>
            b.active &&
            b.remind &&
            b.date.compareTo(
                  day(dateOf(today()).add(const Duration(days: 7))),
                ) <=
                0,
      )
      .toList();
  final warnings = l
      .items('budgets')
      .where((b) => b.period == monthOf(today()) && l.spent(b) >= b.amount * .8)
      .toList();
  await showModalBottomSheet<void>(
    context: c,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(20),
        children: [
          Text('Notifications', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (!l.reminders) const Text('In-app reminders are disabled.'),
          if (l.reminders && due.isEmpty && warnings.isEmpty)
            const Text('You’re all caught up.'),
          if (l.reminders) ...[
            for (final b in due)
              ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: Text(b.name),
                subtitle: Text(
                  '${b.date.compareTo(today()) < 0 ? 'Overdue' : 'Due'} · ${b.date}',
                ),
                trailing: Text(fmt(l, b.amount, b.currency)),
              ),
            for (final b in warnings)
              ListTile(
                leading: const Icon(Icons.warning_amber),
                title: Text('${l.label('categories', b.category)} budget'),
                subtitle: const Text('Approaching or over your limit'),
              ),
          ],
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    ),
  );
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final l = ref.watch(ledgerProvider).requireValue;
    final glassify = ref.watch(glassifyProvider);
    final glass = glassify.valueOrNull ?? true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          c,
          'Settings',
          'Manage your account, preferences and local data.',
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              section(c, 'Appearance'),
              SwitchListTile(
                key: const Key('glassify-effect-switch'),
                contentPadding: EdgeInsets.zero,
                secondary: Icon(glass ? Icons.blur_on : Icons.android),
                title: const Text('Glassify effect'),
                subtitle: Text(
                  glass
                      ? 'Glacier Glass · turn off for Android UI'
                      : 'Android Material UI · turn on for Glacier Glass',
                ),
                value: glass,
                onChanged: glassify.isLoading
                    ? null
                    : (value) async {
                        try {
                          await ref
                              .read(glassifyProvider.notifier)
                              .setEnabled(value);
                        } catch (_) {
                          if (c.mounted) {
                            notice(
                              c,
                              'Unable to save appearance. Please try again.',
                            );
                          }
                        }
                      },
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: l.theme,
                decoration: const InputDecoration(labelText: 'Colour mode'),
                items: [
                  for (final s in ['System', 'Light', 'Dark'])
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => mutate(c, ref, (l) => l.copy(theme: v!)),
              ),
              const SizedBox(height: 8),
              Text(
                'The style is saved on this device and does not change your financial data.',
                style: Theme.of(c).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              section(c, 'Your profile'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  child: Text(l.name.isEmpty ? 'K' : l.name[0].toUpperCase()),
                ),
                title: Text(l.name.isEmpty ? 'Guest' : l.name),
                subtitle: Text(
                  ref.watch(workspaceProvider) == 'demo'
                      ? 'Demo workspace'
                      : ref.watch(workspaceProvider) == 'guest'
                      ? 'Offline workspace'
                      : 'Signed-in · ${ref.watch(syncStatusProvider)}',
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final ctr = TextEditingController(text: l.name);
                  final v = await showDialog<String>(
                    context: c,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Edit profile'),
                      content: TextField(
                        controller: ctr,
                        decoration: const InputDecoration(
                          labelText: 'Display name',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, ctr.text.trim()),
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  );
                  ctr.dispose();
                  if (v != null && c.mounted)
                    await mutate(c, ref, (l) => l.copy(name: v));
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit profile'),
              ),
              const SizedBox(height: 6),
              if (ref.watch(workspaceProvider) == 'demo') ...[
                OutlinedButton.icon(
                  onPressed: () async {
                    await (await ref.read(
                      databaseProvider.future,
                    )).save('demo', demoLedger());
                    ref.invalidate(ledgerProvider);
                  },
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Reset demo data'),
                ),
                OutlinedButton(
                  onPressed: () {
                    ref.read(workspaceProvider.notifier).state = 'guest';
                    c.go('/');
                  },
                  child: const Text('Exit demo'),
                ),
              ] else
                OutlinedButton.icon(
                  onPressed: () async {
                    final db = await ref.read(databaseProvider.future);
                    final demo = await db.load('demo');
                    if (!demo.started) await db.save('demo', demoLedger());
                    if (c.mounted) {
                      ref.read(workspaceProvider.notifier).state = 'demo';
                      c.go('/');
                    }
                  },
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Explore demo'),
                ),
              if (ref.watch(workspaceProvider) != 'demo')
                OutlinedButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: c,
                    useRootNavigator: true,
                    isScrollControlled: true,
                    useSafeArea: true,
                    showDragHandle: true,
                    builder: (_) => const CloudSheet(),
                  ),
                  icon: const Icon(Icons.cloud_outlined),
                  label: const Text('Account & cloud backup'),
                ),
            ],
          ),
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              section(c, 'Preferences & privacy'),
              DropdownButtonFormField<String>(
                value: l.currency,
                decoration: const InputDecoration(
                  labelText: 'Reporting currency',
                ),
                items: [
                  for (final s in currencies)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => mutate(c, ref, (l) => l.copy(currency: v!)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Reports show only the selected currency; no exchange conversion is applied.',
                style: TextStyle(fontSize: 12),
              ),
              if (nativeDevice)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Device lock'),
                  subtitle: const Text(
                    'Require your phone’s screen lock when returning to Kharcha',
                  ),
                  value: ref.watch(deviceLockProvider).valueOrNull ?? false,
                  onChanged: (v) async {
                    final ok = await setDeviceLock(v);
                    if (c.mounted) {
                      ref.invalidate(deviceLockProvider);
                      notice(
                        c,
                        ok
                            ? 'Device lock updated'
                            : 'Set up your device screen lock, then try again.',
                      );
                    }
                  },
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hide balances'),
                subtitle: const Text('Mask figures and charts'),
                value: l.hide,
                onChanged: (v) => mutate(c, ref, (l) => l.copy(hide: v)),
              ),
            ],
          ),
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              section(c, 'Notifications & reminders'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Financial reminders'),
                subtitle: const Text(
                  'Upcoming bills, budget warnings and goal dates',
                ),
                value: l.reminders,
                onChanged: (v) async {
                  if (v && nativeDevice) {
                    final granted = await requestNotificationPermission();
                    if (c.mounted && !granted)
                      notice(
                        c,
                        'Device notifications are disabled. In-app reminders still work.',
                      );
                  }
                  if (c.mounted)
                    await mutate(c, ref, (l) => l.copy(reminders: v));
                },
              ),
              if (nativeDevice)
                TextButton.icon(
                  onPressed: () async {
                    final granted = await requestNotificationPermission();
                    if (c.mounted) {
                      if (granted) await scheduleReminders(l);
                      if (c.mounted)
                        notice(
                          c,
                          granted
                              ? 'Device reminder permission enabled'
                              : 'Permission denied. Enable notifications in device settings.',
                        );
                    }
                  },
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('Enable device notifications'),
                ),
              TextButton.icon(
                onPressed: () => notifications(c, l),
                icon: const Icon(Icons.notifications_outlined),
                label: const Text('View notifications'),
              ),
            ],
          ),
        ),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              section(c, 'Data management'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.download_outlined),
                title: const Text('Export CSV'),
                onTap: () => exportCsv(c, l),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.backup_outlined),
                title: const Text('Create JSON backup'),
                onTap: () => backup(c, l),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.restore),
                title: const Text('Restore JSON backup'),
                onTap: () => restore(c, ref),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.info_outline),
                title: const Text('Local data privacy'),
                subtitle: const Text(
                  'SQLite is protected by the device app sandbox, not encrypted by this app. Keep your device locked.',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class CloudSheet extends ConsumerStatefulWidget {
  const CloudSheet({super.key});
  @override
  ConsumerState<CloudSheet> createState() => _CloudSheetState();
}

class _CloudSheetState extends ConsumerState<CloudSheet> {
  StreamSubscription<AuthState>? authSubscription;
  @override
  void initState() {
    super.initState();
    if (cloudConfigured)
      authSubscription = cloud.auth.onAuthStateChange.listen((event) {
        if (mounted)
          setState(() {
            if (event.event == AuthChangeEvent.passwordRecovery)
              recovery = true;
          });
      });
  }

  final email = TextEditingController(), password = TextEditingController();
  bool busy = false, hidden = true, recovery = false;
  String status = '';
  @override
  void dispose() {
    authSubscription?.cancel();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = '';
    });
    try {
      await task();
      if (mounted) setState(() => status = 'Done.');
    } on AuthException catch (e) {
      if (mounted) setState(() => status = e.message);
    } on FormatException catch (e) {
      if (mounted) setState(() => status = e.message);
    } catch (e) {
      if (mounted)
        setState(
          () => status = 'Cloud operation failed. Local data is unchanged.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final user = cloudConfigured ? cloud.auth.currentUser : null;
    final workspace = ref.watch(workspaceProvider);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Account & cloud backup',
              style: Theme.of(c).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            if (!cloudConfigured)
              const Text(
                'Cloud access is not configured. Guest mode and local backups work without an account. See README for Supabase setup.',
              )
            else if (user == null) ...[
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: password,
                obscureText: hidden,
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => hidden = !hidden),
                    icon: Icon(
                      hidden ? Icons.visibility : Icons.visibility_off,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        await cloud.auth.signInWithPassword(
                          email: email.text.trim(),
                          password: password.text,
                        );
                      }),
                child: const Text('Sign in'),
              ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        if (password.text.length < 8)
                          throw const FormatException(
                            'Use at least 8 characters.',
                          );
                        await cloud.auth.signUp(
                          email: email.text.trim(),
                          password: password.text,
                          emailRedirectTo: 'com.kharcha.app://login-callback',
                        );
                        if (mounted)
                          notice(c, 'Check your email for confirmation.');
                      }),
                child: const Text('Register'),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        await cloud.auth.resetPasswordForEmail(
                          email.text.trim(),
                          redirectTo: 'com.kharcha.app://login-callback',
                        );
                      }),
                child: const Text('Send password reset email'),
              ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        await cloud.auth.signInWithOAuth(
                          OAuthProvider.google,
                          redirectTo: 'com.kharcha.app://login-callback',
                        );
                      }),
                child: const Text('Continue with Google'),
              ),
            ] else ...[
              Text(user.email ?? 'Signed in'),
              if (recovery || ref.watch(passwordRecoveryProvider)) ...[
                TextField(
                  controller: password,
                  obscureText: hidden,
                  decoration: InputDecoration(
                    labelText: 'New password',
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(
                        hidden ? Icons.visibility : Icons.visibility_off,
                      ),
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          if (password.text.length < 8)
                            throw const FormatException(
                              'Use at least 8 characters.',
                            );
                          await cloud.auth.updateUser(
                            UserAttributes(password: password.text),
                          );
                          if (mounted) {
                            ref.read(passwordRecoveryProvider.notifier).state =
                                false;
                            setState(() => recovery = false);
                          }
                        }),
                  child: const Text('Update password'),
                ),
              ] else
                TextButton(
                  onPressed: () => setState(() => recovery = true),
                  child: const Text('Change password'),
                ),
              Text(
                workspace == 'guest'
                    ? 'Guest workspace remains on this device.'
                    : 'Private signed-in workspace',
              ),
              if (workspace == 'guest') ...[
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final db = await ref.read(databaseProvider.future);
                          final existing = await cloudSnapshot();
                          final personal = await db.load(user.id);
                          final guest = ref.read(ledgerProvider).requireValue;
                          if (!guest.started)
                            throw const FormatException(
                              'Create a guest workspace first.',
                            );
                          if (existing != null)
                            throw const FormatException(
                              'This account has a cloud workspace. Open it instead.',
                            );
                          if (personal.started &&
                              personal.encode() != guest.encode())
                            throw const FormatException(
                              'This account has different local records. Open it instead.',
                            );
                          await db.save(user.id, guest);
                          await cloudUpload(guest, 0);
                          await db.save('sync-base:${user.id}', guest);
                          ref.read(workspaceProvider.notifier).state = user.id;
                        }),
                  child: const Text('Copy guest data to new account'),
                ),
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          ref.read(workspaceProvider.notifier).state = user.id;
                        }),
                  child: const Text('Open account workspace'),
                ),
              ] else ...[
                Text(ref.watch(syncStatusProvider)),
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          await ref.read(ledgerProvider.notifier).syncNow();
                        }),
                  icon: const Icon(Icons.sync),
                  label: const Text('Sync now'),
                ),
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          ref.read(workspaceProvider.notifier).state = 'guest';
                        }),
                  child: const Text('Return to guest workspace'),
                ),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final row = await cloudSnapshot();
                          if (!c.mounted) return;
                          if (row != null &&
                              !await confirm(
                                c,
                                'Replace cloud backup?',
                                'Your current local workspace will replace the cloud copy.',
                              ))
                            return;
                          final local = ref.read(ledgerProvider).requireValue;
                          await cloudUpload(
                            local,
                            row?['revision'] as int? ?? 0,
                          );
                          await (await ref.read(
                            databaseProvider.future,
                          )).save('sync-base:${user.id}', local);
                        }),
                  child: const Text('Upload cloud backup'),
                ),
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final row = await cloudSnapshot();
                          if (row == null)
                            throw const FormatException('No cloud backup yet.');
                          final l = Ledger.fromJson(
                            Map<String, dynamic>.from(row['payload'] as Map),
                          );
                          if (c.mounted &&
                              await confirm(
                                c,
                                'Restore cloud backup?',
                                'This replaces records in the signed-in workspace only.',
                              )) {
                            await ref
                                .read(ledgerProvider.notifier)
                                .change((_) => l);
                            await (await ref.read(
                              databaseProvider.future,
                            )).save('sync-base:${user.id}', l);
                          }
                        }),
                  child: const Text('Restore cloud backup'),
                ),
              ],
              TextButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        await cloud.auth.signOut();
                        ref.read(workspaceProvider.notifier).state = 'guest';
                      }),
                child: const Text('Sign out'),
              ),
            ],
            if (busy) const LinearProgressIndicator(),
            if (status.isNotEmpty) Text(status),
            const SizedBox(height: 10),
            const Text(
              'Signed-in workspaces sync automatically when online. Conflicts are never overwritten silently. Guest and demo stay local.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
