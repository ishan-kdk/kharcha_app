import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharcha/core/ledger.dart';
import 'package:kharcha/core/repository.dart';
import 'package:kharcha/core/store.dart';
import 'package:kharcha/main.dart';
import 'package:kharcha/app/design.dart';
import 'package:kharcha/app/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TestRepository implements LedgerRepository {
  final workspaces = <String, Ledger>{};
  @override
  Future<Ledger> load(String workspace) async =>
      workspaces[workspace] ?? Ledger.empty();
  @override
  Future<void> save(String workspace, Ledger ledger) async {
    ledger.validate();
    workspaces[workspace] = ledger;
  }

  @override
  Future<void> close() async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('Kharcha opens guest setup and saves the first workspace', (
    tester,
  ) async {
    final db = TestRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          deviceLockProvider.overrideWith((ref) async => false),
        ],
        child: const KharchaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Make every rupee count.'), findsOneWidget);
    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle();
    expect(find.text('Set up your workspace'), findsOneWidget);
    final create = find.text('Create workspace');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(db.workspaces['guest']?.started, isTrue);
    expect(
      db.workspaces['guest']?.items('accounts').single.name,
      'Cash wallet',
    );
    expect(find.text('Overview'), findsOneWidget);
  });
  testWidgets('Demo mobile dashboard, detail and financial privacy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = TestRepository();
    db.workspaces['guest'] = demoLedger().copy(name: 'Rabin');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          deviceLockProvider.overrideWith((ref) async => false),
        ],
        child: const KharchaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Good to see you, Rabin.'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide balances'));
    await tester.pumpAndSettle();
    expect(db.workspaces['guest']!.hide, isTrue);
    expect(find.text('••••••'), findsWidgets);
    await tester.tap(find.byTooltip('Show balances'));
    await tester.pumpAndSettle();
    expect(db.workspaces['guest']!.hide, isFalse);
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(find.text('Transactions'), findsWidgets);
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Reports'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('Small mobile transaction creation and detail workflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = TestRepository();
    db.workspaces['guest'] = Ledger.empty()
        .copy(started: true)
        .put(
          'accounts',
          const Entry(id: 'wallet', name: 'Cash', type: 'Cash', amount: 100000),
        );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          deviceLockProvider.overrideWith((ref) async => false),
        ],
        child: const KharchaApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('New transaction'), findsOneWidget);
    final amount = find.byType(TextFormField).first;
    await tester.enterText(amount, '123.45');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Transaction name'),
      'Lunch',
    );
    final save = find.text('Create transaction');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final ledger = db.workspaces['guest']!;
    expect(ledger.items('transactions').single.amount, 12345);
    expect(ledger.balance(ledger.items('accounts').single), 87655);
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lunch'));
    await tester.tap(find.text('Lunch'));
    await tester.pumpAndSettle();
    expect(find.text('Edit transaction'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Appearance switch restyles the entire app without touching the ledger',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = TestRepository();
      db.workspaces['guest'] = demoLedger().copy(name: 'Rabin', theme: 'Dark');
      final before = db.workspaces['guest']!.encode();
      router.go('/');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWith((ref) async => db),
            deviceLockProvider.overrideWith((ref) async => false),
          ],
          child: const KharchaApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      final toggle = find.byKey(const Key('glassify-effect-switch'));
      await tester.ensureVisible(toggle);
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(usesGlass(tester.element(toggle)), isTrue);
      expect(Theme.of(tester.element(toggle)).brightness, Brightness.dark);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(usesGlass(tester.element(toggle)), isFalse);
      expect(Theme.of(tester.element(toggle)).brightness, Brightness.dark);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(db.workspaces['guest']!.encode(), before);
      expect(
        (await SharedPreferences.getInstance()).getBool(glassifyPreferenceKey),
        isFalse,
      );

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Good to see you, Rabin.'), findsOneWidget);
      expect(find.byType(Card), findsWidgets);
      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();
      expect(find.text('Transactions'), findsWidgets);
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(usesGlass(tester.element(toggle)), isTrue);
      expect(find.byType(NavigationBar), findsNothing);
      expect(db.workspaces['guest']!.encode(), before);
      expect(tester.takeException(), isNull);
    },
  );
}
