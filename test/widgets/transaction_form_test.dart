import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/app.dart';
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/shared/providers/app_providers.dart';

import '../helpers/test_database.dart';

Future<void> _pumpForDatabase(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 350));
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  }
  await tester.pump();
}

Future<void> _openApp(WidgetTester tester, AppDatabase database) async {
  tester.view.physicalSize = const Size(1080, 4800);
  tester.view.devicePixelRatio = 3;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [appDatabaseProvider.overrideWithValue(database)],
      child: const PaisaTrackApp(),
    ),
  );
  await _pumpForDatabase(tester);
}

Future<void> _openNewTransaction(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Add transaction'));
  await _pumpForDatabase(tester);
  expect(find.text('New transaction'), findsOneWidget);
}

Finder get _formScrollable => find
    .descendant(
      of: find.byKey(const Key('transaction_form_scroll')),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _enterText(WidgetTester tester, Key key, String value) async {
  final finder = find.byKey(key);
  await tester.scrollUntilVisible(finder, 140, scrollable: _formScrollable);
  await tester.pump();
  await tester.enterText(finder, value);
  await tester.pump();
}

Future<void> _selectCategory(WidgetTester tester, String id) async {
  final finder = find.byKey(ValueKey('transaction_category_$id'));
  await tester.scrollUntilVisible(finder, 140, scrollable: _formScrollable);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _openTransactionFromList(WidgetTester tester, String title) async {
  await tester.tap(find.text(title));
  await _pumpForDatabase(tester);
}

String _fieldText(WidgetTester tester, Key key) {
  final editable = tester.widget<EditableText>(
    find.descendant(of: find.byKey(key), matching: find.byType(EditableText)),
  );
  return editable.controller.text;
}

void main() {
  late AppDatabase database;

  setUp(() async {
    database = await openTestDatabase();
  });

  tearDown(() async {
    await database.close();
  });

  testWidgets('form validates amount, title and category', (tester) async {
    await _openApp(tester, database);
    await _openNewTransaction(tester);

    await tester.tap(find.byKey(const Key('transaction_save_button')));
    await tester.pump();

    expect(find.text('Enter a valid amount greater than zero'), findsOneWidget);
    expect(find.text('Enter a title'), findsOneWidget);
    expect(find.text('Choose a category'), findsOneWidget);

    await _enterText(tester, const Key('transaction_amount_field'), '0');
    await _enterText(tester, const Key('transaction_title_field'), '   ');
    await tester.tap(find.byKey(const Key('transaction_save_button')));
    await tester.pump();

    expect(find.text('Enter a valid amount greater than zero'), findsOneWidget);
    expect(find.text('Enter a title'), findsOneWidget);
  });

  testWidgets('creates, edits and deletes a transaction end to end', (
    tester,
  ) async {
    await _openApp(tester, database);
    await _openNewTransaction(tester);

    await _enterText(tester, const Key('transaction_amount_field'), '120.50');
    await _enterText(tester, const Key('transaction_title_field'), 'Biryani');
    await _selectCategory(tester, 'cat_food');
    await _enterText(tester, const Key('transaction_person_field'), 'Dad');
    await _enterText(
      tester,
      const Key('transaction_notes_field'),
      'Dinner with friends',
    );
    await tester.tap(find.byKey(const Key('transaction_save_button')));
    await _pumpForDatabase(tester);
    await tester.pump(const Duration(seconds: 5));

    final db = (await tester.runAsync(() => database.database))!;
    var rows = (await tester.runAsync(() => db.query('transactions')))!;
    expect(rows.length, 1);
    expect(rows.single['amount_paise'], 12050);
    expect(rows.single['title'], 'Biryani');
    expect(rows.single['category_id'], 'cat_food');
    expect(rows.single['person_name'], 'Dad');
    expect(rows.single['notes'], 'Dinner with friends');
    expect(rows.single['type'], 'expense');
    expect(find.text('PaisaTrack'), findsOneWidget);
    expect(find.text('Biryani'), findsOneWidget);

    await _openTransactionFromList(tester, 'Biryani');
    expect(find.text('Edit transaction'), findsOneWidget);
    expect(_fieldText(tester, const Key('transaction_amount_field')), '120.50');
    expect(_fieldText(tester, const Key('transaction_title_field')), 'Biryani');

    await _enterText(tester, const Key('transaction_amount_field'), '250');
    await _enterText(
      tester,
      const Key('transaction_title_field'),
      'Chicken biryani',
    );
    await tester.tap(find.byKey(const Key('transaction_save_button')));
    await _pumpForDatabase(tester);

    rows = (await tester.runAsync(() => db.query('transactions')))!;
    expect(rows.length, 1);
    expect(rows.single['amount_paise'], 25000);
    expect(rows.single['title'], 'Chicken biryani');
    expect(find.text('Chicken biryani'), findsOneWidget);

    await _openTransactionFromList(tester, 'Chicken biryani');
    await tester.tap(find.byTooltip('Delete transaction'));
    await _pumpForDatabase(tester);

    expect(find.text('Delete transaction?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await _pumpForDatabase(tester);

    rows = (await tester.runAsync(() => db.query('transactions')))!;
    expect(rows, isEmpty);
    expect(find.textContaining('No activity in'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('switching to income saves against an income category', (
    tester,
  ) async {
    await _openApp(tester, database);
    await _openNewTransaction(tester);

    await tester.tap(find.text('Income'));
    await tester.pump();
    await _enterText(tester, const Key('transaction_amount_field'), '30000');
    await _enterText(
      tester,
      const Key('transaction_title_field'),
      'November salary',
    );
    await _selectCategory(tester, 'cat_salary');
    await tester.tap(find.byKey(const Key('transaction_save_button')));
    await _pumpForDatabase(tester);

    final db = (await tester.runAsync(() => database.database))!;
    final rows = (await tester.runAsync(() => db.query('transactions')))!;
    expect(rows.length, 1);
    expect(rows.single['type'], 'income');
    expect(rows.single['category_id'], 'cat_salary');
    expect(rows.single['amount_paise'], 3000000);

    await tester.pump(const Duration(seconds: 5));
  });
}
