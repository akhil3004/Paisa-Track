import 'package:sqflite/sqflite.dart';

/// Increment this when the schema changes and add a migration below.
const int kDatabaseVersion = 1;

const List<String> schemaV1Statements = <String>[
  '''
  CREATE TABLE categories (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('expense', 'income')),
    icon TEXT,
    color TEXT,
    is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
    created_at TEXT
  )
  ''',
  '''
  CREATE TABLE recurring_rules (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL CHECK (type IN ('expense', 'income')),
    title TEXT NOT NULL,
    amount_paise INTEGER NOT NULL CHECK (amount_paise > 0),
    category_id TEXT NOT NULL,
    notes TEXT,
    person_name TEXT,
    payment_method TEXT,
    frequency TEXT NOT NULL CHECK (frequency IN ('daily', 'weekly', 'monthly', 'yearly')),
    start_date TEXT NOT NULL,
    end_date TEXT,
    next_due_date TEXT NOT NULL,
    last_generated_date TEXT,
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    FOREIGN KEY (category_id) REFERENCES categories (id) ON UPDATE CASCADE ON DELETE RESTRICT
  )
  ''',
  '''
  CREATE TABLE transactions (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL CHECK (type IN ('expense', 'income')),
    amount_paise INTEGER NOT NULL CHECK (amount_paise > 0),
    title TEXT NOT NULL,
    notes TEXT,
    person_name TEXT,
    category_id TEXT NOT NULL,
    payment_method TEXT,
    transaction_date TEXT NOT NULL CHECK (length(transaction_date) = 10),
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    recurring_rule_id TEXT,
    FOREIGN KEY (category_id) REFERENCES categories (id) ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY (recurring_rule_id) REFERENCES recurring_rules (id) ON DELETE SET NULL
  )
  ''',
  '''
  CREATE TABLE budgets (
    id TEXT PRIMARY KEY,
    category_id TEXT,
    amount_paise INTEGER NOT NULL CHECK (amount_paise >= 0),
    month TEXT NOT NULL CHECK (length(month) = 7),
    created_at TEXT,
    updated_at TEXT,
    FOREIGN KEY (category_id) REFERENCES categories (id) ON UPDATE CASCADE ON DELETE CASCADE
  )
  ''',
  '''
  CREATE TABLE app_settings (
    key TEXT PRIMARY KEY,
    value TEXT
  )
  ''',
  'CREATE INDEX idx_categories_type ON categories (type)',
  'CREATE INDEX idx_transactions_transaction_date ON transactions (transaction_date)',
  'CREATE INDEX idx_transactions_category_id ON transactions (category_id)',
  'CREATE INDEX idx_transactions_type ON transactions (type)',
  'CREATE INDEX idx_transactions_person_name ON transactions (person_name)',
  'CREATE INDEX idx_transactions_title ON transactions (title)',
  'CREATE INDEX idx_transactions_created_at ON transactions (created_at)',
  'CREATE INDEX idx_transactions_recurring_rule_id ON transactions (recurring_rule_id)',
  '''
  CREATE UNIQUE INDEX uq_transactions_recurring_occurrence
    ON transactions (recurring_rule_id, transaction_date)
    WHERE recurring_rule_id IS NOT NULL
  ''',
  'CREATE INDEX idx_budgets_month ON budgets (month)',
  '''
  CREATE UNIQUE INDEX uq_budgets_overall_month
    ON budgets (month)
    WHERE category_id IS NULL
  ''',
  '''
  CREATE UNIQUE INDEX uq_budgets_category_month
    ON budgets (category_id, month)
    WHERE category_id IS NOT NULL
  ''',
  'CREATE INDEX idx_recurring_rules_next_due_date ON recurring_rules (next_due_date)',
  'CREATE INDEX idx_recurring_rules_active ON recurring_rules (is_active)',
];

Future<void> createSchemaV1(DatabaseExecutor db) async {
  for (final statement in schemaV1Statements) {
    await db.execute(statement);
  }
}

/// Ordered migrations keyed by the version they upgrade *to*.
///
/// Version 1 is created by [createSchemaV1]. Future versions add an entry here
/// so existing databases are upgraded in-place without deleting user data.
final Map<int, Future<void> Function(DatabaseExecutor db)> schemaMigrations =
    <int, Future<void> Function(DatabaseExecutor db)>{
      // 2: (db) async { await db.execute('ALTER TABLE ...'); },
    };

Future<void> migrateDatabase(
  DatabaseExecutor db,
  int oldVersion,
  int newVersion,
) async {
  if (newVersion < oldVersion) {
    throw StateError(
      'Refusing to downgrade database from v$oldVersion to v$newVersion.',
    );
  }
  for (var target = oldVersion + 1; target <= newVersion; target++) {
    final migration = schemaMigrations[target];
    if (migration == null) {
      throw StateError(
        'No database migration registered for version $target. '
        'Existing data was left untouched.',
      );
    }
    await migration(db);
  }
}
