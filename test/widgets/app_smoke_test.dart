import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/app.dart';
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/shared/providers/app_providers.dart';

import '../helpers/test_database.dart';

Future<void> _pumpForDatabase(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 25));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
  }
  await tester.pump();
}

void main() {
  late AppDatabase database;

  setUp(() async {
    database = await openTestDatabase();
  });

  tearDown(() async {
    await database.close();
  });

  testWidgets('app starts on the dashboard and navigation preserves screens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: const PaisaTrackApp(),
      ),
    );
    await _pumpForDatabase(tester);

    expect(find.text('PaisaTrack'), findsOneWidget);
    expect(find.text('Current balance'), findsOneWidget);
    expect(find.textContaining('No activity in'), findsOneWidget);

    await tester.tap(find.text('Transactions'));
    await _pumpForDatabase(tester);

    expect(find.textContaining('No transactions in'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await _pumpForDatabase(tester);

    expect(find.text('Current balance'), findsOneWidget);
  });
}
