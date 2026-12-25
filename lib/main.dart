import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/design.dart';
import 'app/appearance.dart';
import 'core/cloud.dart';
import 'core/ledger.dart';
import 'core/store.dart';
import 'core/device_services.dart';
import 'features/forms.dart';
import 'features/screens.dart';
import 'features/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initCloud();
  } catch (_) {
    runApp(const ProviderScope(child: KharchaApp(cloudError: true)));
    return;
  }
  runApp(const ProviderScope(child: KharchaApp()));
}

final rootNavigatorKey = GlobalKey<NavigatorState>();
final router = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/',
  routes: [
    ShellRoute(
      builder: (c, s, child) => AppShell(path: s.uri.path, child: child),
      routes: [
        GoRoute(
          path: '/',
          builder: (c, s) => const PageBody(path: '/', child: HomeScreen()),
        ),
        GoRoute(
          path: '/activity',
          builder: (c, s) =>
              const PageBody(path: '/activity', child: ActivityScreen()),
        ),
        GoRoute(
          path: '/insights',
          builder: (c, s) =>
              const PageBody(path: '/insights', child: InsightsScreen()),
        ),
        GoRoute(
          path: '/more',
          builder: (c, s) => const PageBody(path: '/more', child: MoreScreen()),
        ),
        for (final kind in [
          'accounts',
          'budgets',
          'goals',
          'bills',
          'categories',
        ])
          GoRoute(
            path: '/$kind',
            builder: (c, s) =>
                PageBody(path: '/$kind', child: ToolScreen(kind)),
          ),
        GoRoute(
          path: '/settings',
          builder: (c, s) =>
              const PageBody(path: '/settings', child: SettingsScreen()),
        ),
      ],
    ),
  ],
);

/// Scroll belongs to the route content, not the nested Navigator. This
/// keeps growing dashboards and keyboard layouts within the viewport.
class PageBody extends ConsumerWidget {
  final String path;
  final Widget child;
  const PageBody({super.key, required this.path, required this.child});
  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    key: PageStorageKey(path),
    padding: const EdgeInsets.fromLTRB(16, 9, 16, 25),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ref.watch(workspaceProvider) == 'demo')
          GlassCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.science_outlined),
                const SizedBox(width: 8),
                const Expanded(child: Text('Demo workspace · sample data')),
                TextButton(
                  onPressed: () {
                    ref.read(workspaceProvider.notifier).state = 'guest';
                    context.go('/');
                  },
                  child: const Text('Exit'),
                ),
              ],
            ),
          ),
        child,
      ],
    ),
  );
}

class KharchaApp extends ConsumerStatefulWidget {
  final bool cloudError;
  const KharchaApp({super.key, this.cloudError = false});
  @override
  ConsumerState<KharchaApp> createState() => _KharchaAppState();
}

class _KharchaAppState extends ConsumerState<KharchaApp>
    with WidgetsBindingObserver {
  bool locked = false,
      authenticating = false,
      lockReady = false,
      lockRequired = false;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        lockRequired &&
        !authenticating &&
        !deviceAuthInProgress &&
        mounted)
      setState(() => locked = true);
    if (state == AppLifecycleState.resumed && cloudConfigured)
      unawaited(ref.read(ledgerProvider.notifier).syncNow());
  }

  Future<void> unlock() async {
    if (authenticating) return;
    setState(() => authenticating = true);
    final ok = await authenticateDevice();
    if (mounted)
      setState(() {
        authenticating = false;
        if (ok) locked = false;
      });
  }

  StreamSubscription<AuthState>? authSubscription;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (cloudConfigured)
      authSubscription = cloud.auth.onAuthStateChange.listen((event) {
        if (event.event == AuthChangeEvent.passwordRecovery) {
          ref.read(passwordRecoveryProvider.notifier).state = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final ctx = rootNavigatorKey.currentContext;
            if (ctx != null && mounted && !locked)
              showModalBottomSheet<void>(
                context: ctx,
                useRootNavigator: true,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => const CloudSheet(),
              );
          });
        }
        final workspace = ref.read(workspaceProvider);
        if (workspace != 'guest' &&
            workspace != 'demo' &&
            event.session?.user.id != workspace) {
          ref.read(workspaceProvider.notifier).state = 'guest';
        }
      });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final lockValue = ref.watch(deviceLockProvider);
    if (lockValue.hasValue) {
      final enabled = lockValue.requireValue;
      if (!lockReady) {
        lockReady = true;
        locked = enabled;
      }
      lockRequired = enabled;
      if (!enabled) locked = false;
    }
    final value = ref.watch(ledgerProvider);
    final l = value.valueOrNull;
    final theme = l?.theme == 'Dark'
        ? ThemeMode.dark
        : l?.theme == 'Light'
        ? ThemeMode.light
        : ThemeMode.system;
    final glass = ref.watch(glassifyProvider).valueOrNull ?? true;
    return MaterialApp.router(
      title: 'Kharcha',
      debugShowCheckedModeBanner: false,
      theme: glass
          ? glacier(Brightness.light)
          : androidMaterial(Brightness.light),
      darkTheme: glass
          ? glacier(Brightness.dark)
          : androidMaterial(Brightness.dark),
      themeMode: theme,
      routerConfig: router,
      builder: (context, child) => Stack(
        children: [
          if (lockReady && !locked)
            child ?? const SizedBox.shrink()
          else
            Positioned.fill(
              child: GlacierBackground(
                child: Scaffold(
                  body: SafeArea(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_outline, size: 54),
                            const SizedBox(height: 18),
                            Text(
                              lockReady
                                  ? 'Kharcha is locked'
                                  : 'Opening Kharcha',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              lockReady
                                  ? 'Use your device screen lock to continue.'
                                  : 'Your workspace stays on this device.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            if (lockReady)
                              FilledButton.icon(
                                onPressed: authenticating ? null : unlock,
                                icon: const Icon(Icons.lock_open),
                                label: Text(
                                  authenticating ? 'Authenticating…' : 'Unlock',
                                ),
                              )
                            else
                              const CircularProgressIndicator(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class AppShell extends ConsumerWidget {
  final String path;
  final Widget child;
  const AppShell({super.key, required this.path, required this.child});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final value = ref.watch(ledgerProvider);
    return GlacierBackground(
      child: value.when(
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (e, s) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Unable to open your workspace. Existing records have not been changed.',
                  ),
                  FilledButton(
                    onPressed: () => ref.invalidate(ledgerProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (l) {
          if (!l.started) return const Welcome();
          final index = path == '/'
              ? 0
              : path == '/activity'
              ? 1
              : path == '/insights'
              ? 3
              : 4;
          final title =
              {
                '/': 'Overview',
                '/activity': 'Transactions',
                '/insights': 'Reports',
                '/more': 'More',
                '/accounts': 'Accounts',
                '/budgets': 'Budgets',
                '/goals': 'Savings goals',
                '/bills': 'Bills & recurring',
                '/categories': 'Categories',
                '/settings': 'Settings',
              }[path] ??
              'Kharcha';
          final glass = usesGlass(c);
          void selectDestination(int i) {
            if (i == 2) {
              editor(c, 'transactions');
              return;
            }
            c.go(['/', '/activity', '', '/insights', '/more'][i]);
          }

          return Scaffold(
            appBar: AppBar(
              leading: index == 4 && path != '/more'
                  ? IconButton(
                      tooltip: 'Back',
                      onPressed: () => c.canPop() ? c.pop() : c.go('/more'),
                      icon: const Icon(Icons.arrow_back),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(10),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: emerald,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: Text(
                            'k.',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              fontSize: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
              leadingWidth: 44,
              title: Text(
                title,
                style: glass
                    ? const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)
                    : null,
              ),
              actions: [
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => notifications(c, l),
                  icon: Badge(
                    isLabelVisible:
                        l.reminders &&
                        l
                            .items('bills')
                            .any(
                              (b) =>
                                  b.active &&
                                  b.remind &&
                                  b.date.compareTo(
                                        day(
                                          dateOf(
                                            today(),
                                          ).add(const Duration(days: 7)),
                                        ),
                                      ) <=
                                      0,
                            ),
                    child: const Icon(Icons.notifications_none),
                  ),
                ),
                IconButton(
                  tooltip: 'Profile',
                  onPressed: () => c.push('/settings'),
                  icon: CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xffdcebd4),
                    child: Text(
                      l.name.isEmpty ? 'K' : l.name[0].toUpperCase(),
                      style: const TextStyle(
                        color: teal,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: child,
                ),
              ),
            ),
            bottomNavigationBar: !glass
                ? NavigationBar(
                    selectedIndex: index,
                    onDestinationSelected: selectDestination,
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home),
                        label: 'Home',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.receipt_long_outlined),
                        selectedIcon: Icon(Icons.receipt_long),
                        label: 'Activity',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.add_circle_outline),
                        label: 'Add',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.bar_chart_outlined),
                        selectedIcon: Icon(Icons.bar_chart),
                        label: 'Insights',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.more_horiz),
                        label: 'More',
                      ),
                    ],
                  )
                : SafeArea(
                    top: false,
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          c,
                        ).colorScheme.surface.withValues(alpha: .86),
                        borderRadius: BorderRadius.circular(25),
                        border: Border.all(color: Colors.white38),
                      ),
                      child: Row(
                        children: [
                          for (int i = 0; i < 5; i++)
                            Expanded(
                              child: Semantics(
                                selected: index == i,
                                button: true,
                                label: [
                                  'Home',
                                  'Activity',
                                  'Quick Add',
                                  'Insights',
                                  'More',
                                ][i],
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => selectDestination(i),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 7,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (i == 2)
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: BoxDecoration(
                                              color: emerald,
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                            ),
                                            child: const Icon(
                                              Icons.add,
                                              color: Colors.white,
                                            ),
                                          )
                                        else
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: index == i
                                                  ? Theme.of(c)
                                                        .colorScheme
                                                        .primary
                                                        .withValues(alpha: .13)
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                            ),
                                            child: Icon(
                                              [
                                                Icons.home_outlined,
                                                Icons.receipt_long_outlined,
                                                Icons.add,
                                                Icons.bar_chart_outlined,
                                                Icons.more_horiz,
                                              ][i],
                                              color: index == i
                                                  ? Theme.of(
                                                      c,
                                                    ).colorScheme.primary
                                                  : null,
                                              size: 23,
                                            ),
                                          ),
                                        Text(
                                          [
                                            'Home',
                                            'Activity',
                                            'Add',
                                            'Insights',
                                            'More',
                                          ][i],
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: index == i
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class Welcome extends ConsumerStatefulWidget {
  const Welcome({super.key});
  @override
  ConsumerState<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends ConsumerState<Welcome> {
  final name = TextEditingController(),
      account = TextEditingController(text: 'Cash wallet'),
      opening = TextEditingController(text: '0');
  final form = GlobalKey<FormState>();
  String currency = 'NPR', accountType = 'Cash';
  bool setup = false, busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    account.dispose();
    opening.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 74,
                  height: 74,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: emerald,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Text(
                    'k.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Welcome to Kharcha',
                  textAlign: TextAlign.center,
                  style: Theme.of(c).textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Make every rupee count.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 19),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Track income, spending, budgets and savings in one private workspace.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (!setup) ...[
                  FilledButton.icon(
                    onPressed: () => setState(() => setup = true),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Start a personal tracker'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => setState(() => setup = true),
                    child: const Text('Continue as guest'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () async {
                            setState(() => busy = true);
                            try {
                              final db = await ref.read(
                                databaseProvider.future,
                              );
                              await db.save('demo', demoLedger());
                              if (mounted)
                                ref.read(workspaceProvider.notifier).state =
                                    'demo';
                            } finally {
                              if (mounted) setState(() => busy = false);
                            }
                          },
                    icon: const Icon(Icons.science_outlined),
                    label: const Text('Explore demo'),
                  ),
                  TextButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: c,
                      useRootNavigator: true,
                      isScrollControlled: true,
                      useSafeArea: true,
                      showDragHandle: true,
                      builder: (_) => const CloudSheet(),
                    ),
                    child: const Text('Account sign in'),
                  ),
                ] else
                  GlassCard(
                    child: Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Set up your workspace',
                            style: Theme.of(c).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: name,
                            decoration: const InputDecoration(
                              labelText: 'Display name (optional)',
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField(
                            value: currency,
                            decoration: const InputDecoration(
                              labelText: 'Base currency',
                            ),
                            items: [
                              for (final a in currencies)
                                DropdownMenuItem(value: a, child: Text(a)),
                            ],
                            onChanged: (v) => setState(() => currency = v!),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: account,
                            decoration: const InputDecoration(
                              labelText: 'First account name',
                            ),
                            validator: (v) => (v ?? '').trim().isEmpty
                                ? 'Enter a name'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: accountType,
                            decoration: const InputDecoration(
                              labelText: 'Account type',
                            ),
                            items: [
                              for (final type in [
                                'Cash',
                                'Bank account',
                                'Savings account',
                                'Digital wallet',
                                'Other',
                              ])
                                DropdownMenuItem(
                                  value: type,
                                  child: Text(type),
                                ),
                            ],
                            onChanged: (v) => setState(() => accountType = v!),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: opening,
                            decoration: const InputDecoration(
                              labelText: 'Opening balance',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                          ),
                          if (error != null)
                            Text(
                              error!,
                              style: TextStyle(
                                color: Theme.of(c).colorScheme.error,
                              ),
                            ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: busy
                                ? null
                                : () async {
                                    if (!form.currentState!.validate()) return;
                                    setState(() => busy = true);
                                    try {
                                      final a = parseAmount(
                                        opening.text,
                                        signed: true,
                                      );
                                      await ref
                                          .read(ledgerProvider.notifier)
                                          .change(
                                            (l) => l
                                                .copy(
                                                  name: name.text.trim(),
                                                  currency: currency,
                                                  started: true,
                                                )
                                                .put(
                                                  'accounts',
                                                  Entry(
                                                    id: uid(),
                                                    name: account.text.trim(),
                                                    type: accountType,
                                                    amount: a,
                                                    currency: currency,
                                                  ),
                                                ),
                                          );
                                    } catch (e) {
                                      if (mounted)
                                        setState(
                                          () => error = e is FormatException
                                              ? e.message
                                              : 'Unable to create workspace.',
                                        );
                                    } finally {
                                      if (mounted) setState(() => busy = false);
                                    }
                                  },
                            child: Text(
                              busy ? 'Creating…' : 'Create workspace',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                const Text(
                  'Offline first · No registration required',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
