import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'ledger.dart';

const cloudUrl = String.fromEnvironment('SUPABASE_URL');
const cloudKey = String.fromEnvironment('SUPABASE_ANON_KEY');
bool _cloudReady = false;
bool get cloudConfigured => _cloudReady;

class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();
  static const _store = FlutterSecureStorage();
  static const _key = 'kharcha.supabase.session';
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => await _store.containsKey(key: _key);
  @override
  Future<String?> accessToken() => _store.read(key: _key);
  @override
  Future<void> removePersistedSession() => _store.delete(key: _key);
  @override
  Future<void> persistSession(String persistSessionString) =>
      _store.write(key: _key, value: persistSessionString);
}

Future<void> initCloud() async {
  if (cloudUrl.isNotEmpty && cloudKey.isNotEmpty)
    await Supabase.initialize(
      url: cloudUrl,
      anonKey: cloudKey,
      authOptions: const FlutterAuthClientOptions(
        localStorage: SecureSessionStorage(),
      ),
    );
  _cloudReady = cloudUrl.isNotEmpty && cloudKey.isNotEmpty;
}

SupabaseClient get cloud => Supabase.instance.client;
Future<Map<String, dynamic>?> cloudSnapshot() async {
  final user = cloud.auth.currentUser;
  if (user == null) throw const FormatException('Sign in first.');
  final row = await cloud
      .from('workspace_backups')
      .select('revision,payload')
      .eq('owner', user.id)
      .maybeSingle();
  return row;
}

Future<void> cloudUpload(Ledger l, int expectedRevision) async {
  l.validate();
  await cloud.rpc(
    'save_workspace',
    params: {
      'expected_revision': expectedRevision,
      'new_payload': jsonDecode(l.encode()),
    },
  );
}
