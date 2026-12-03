import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_track/core/database/app_database.dart';
import 'package:paisa_track/features/export/services/csv_export_service.dart';

import '../helpers/test_database.dart';

void main() {
  late AppDatabase database;
  late CsvExportService service;

  setUp(() async {
    database = await openTestDatabase();
    service = CsvExportService(database);
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> seed() async {
    final db = await database.database;
    await insertTransaction(
      db,
      id: 't1',
      type: 'expense',
      amountPaise: 123456,
      title: 'Normal row',
      categoryId: 'cat_food',
      transactionDate: '2026-10-15',
      notes: 'Plain note',
      personName: 'Ravi',
      paymentMethod: 'UPI',
    );
    await insertTransaction(
      db,
      id: 't2',
      type: 'income',
      amountPaise: 500000,
      title: 'Salary, "November"',
      categoryId: 'cat_salary',
      transactionDate: '2026-11-01',
      notes: 'Line one\nLine two, with comma\nHe said "hi"',
      personName: 'दीपा',
      paymentMethod: 'Bank transfer',
    );
  }

  List<String> physicalLines(String csv) {
    final body = csv.codeUnitAt(0) == 0xFEFF ? csv.substring(1) : csv;
    return body.trimRight().split('\n');
  }

  test('exports a UTF-8 BOM, header row and all columns', () async {
    await seed();
    final csv = await service.exportAll();

    expect(csv.codeUnitAt(0), 0xFEFF); // BOM so Excel keeps ₹/Devanagari.
    final lines = physicalLines(csv);
    expect(lines.first, CsvExportService.headers.join(','));
    expect(lines, hasLength(5)); // header + t1 + t2 spanning 3 physical lines
    expect(csv, contains('123456')); // raw paise column
    expect(csv, contains('1234.56')); // rupee column
    expect(csv, contains('INR'));
  });

  test('escapes commas, quotes and multiline notes (RFC 4180)', () async {
    await seed();
    final csv = await service.exportAll();

    // Title with comma and doubled quotes.
    expect(csv, contains('"Salary, ""November"""'));
    // Multiline notes wrapped in one quoted field.
    expect(csv, contains('"Line one\nLine two, with comma\nHe said ""hi"""'));
    // Unicode survives.
    expect(csv, contains('दीपा'));

    // Single-line record decodes field-for-field.
    final t1Line = physicalLines(csv).firstWhere((line) => line.startsWith('t1,'));
    final t1 = CsvExportService.decodeLine(t1Line);
    expect(t1[0], 't1');
    expect(t1[1], 'expense');
    expect(t1[2], '123456');
    expect(t1[3], '1234.56');
    expect(t1[4], 'INR');
    expect(t1[5], 'Normal row');
    expect(t1[6], 'Food');
    expect(t1[7], 'Plain note');
    expect(t1[8], 'Ravi');
    expect(t1[9], 'UPI');
    expect(t1[10], '2026-10-15');
    expect(t1[11], isNotEmpty); // created_at
    expect(t1[12], isNotEmpty); // updated_at
  });

  test('month scope filters by transaction_date only', () async {
    await seed();
    final october = await service.exportMonth('2026-10');
    final november = await service.exportMonth('2026-11');

    expect(october, contains('Normal row'));
    expect(october, isNot(contains('Salary')));
    expect(november, contains('Salary'));
    expect(november, isNot(contains('Normal row')));
  });

  test('range scope filters inclusive of both ends', () async {
    await seed();
    final ranged = await service.exportTransactions(
      start: '2026-10-15',
      end: '2026-10-15',
    );
    expect(ranged, contains('Normal row'));
    expect(ranged, isNot(contains('Salary')));

    final empty = await service.exportTransactions(
      start: '2027-01-01',
      end: '2027-01-31',
    );
    expect(physicalLines(empty), hasLength(1)); // header only
  });
}
