import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../shared/providers/app_providers.dart';
import '../providers/export_providers.dart';
import '../services/backup_service.dart';

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  bool _busy = false;

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.expense : null,
        ),
      );
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on BackupValidationException catch (error) {
      _toast(error.message, isError: true);
    } catch (_) {
      _toast('That did not work. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _timestamp() {
    final now = DateTime.now();
    return now
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first
        .replaceAll('T', '_');
  }

  Future<File> _writeFile(String name, String content) async {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}$name');
    return file.writeAsString(content, flush: true);
  }

  Future<void> _shareFile(File file, {String? text}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: text,
        title: file.uri.pathSegments.last,
      ),
    );
  }

  Future<void> _exportCsv(String scope) async {
    await _run(() async {
      final service = ref.read(csvExportServiceProvider);
      final monthKey = AppDate.monthKeyFromDate(ref.read(selectedMonthProvider));
      final String csv;
      final String suffix;
      switch (scope) {
        case 'month':
          csv = await service.exportMonth(monthKey);
          suffix = monthKey;
        case 'range':
          final now = DateTime.now();
          final start = DateTime(now.year, now.month - 1, 1);
          csv = await service.exportTransactions(
            start: AppDate.firstDayOfMonth(start),
            end: AppDate.ymd(now),
          );
          suffix = 'last_month_to_today';
        default:
          csv = await service.exportAll();
          suffix = 'all';
      }
      final file = await _writeFile('paisatransactions_$suffix.csv', csv);
      await _shareFile(
        file,
        text: 'PaisaTrack transactions ($suffix). Open in a spreadsheet app.',
      );
      _toast('CSV ready to share or save.');
    });
  }

  Future<void> _exportCsvCustom() async {
    final now = DateTime.now();
    final start = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: 'Range start',
    );
    if (start == null || !mounted) return;
    final end = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: start,
      lastDate: now,
      helpText: 'Range end',
    );
    if (end == null || !mounted) return;

    await _run(() async {
      final service = ref.read(csvExportServiceProvider);
      final startKey = AppDate.ymd(start);
      final endKey = AppDate.ymd(end);
      final csv = await service.exportTransactions(
        start: startKey,
        end: endKey,
      );
      final file = await _writeFile(
        'paisatransactions_${startKey}_$endKey.csv',
        csv,
      );
      await _shareFile(
        file,
        text:
            'PaisaTrack transactions ($startKey → $endKey). '
            'Open in a spreadsheet app.',
      );
      _toast('CSV ready to share or save.');
    });
  }

  Future<void> _createBackup() async {
    await _run(() async {
      final service = ref.read(backupServiceProvider);
      final payload = await service.createBackup();
      final encoded = service.encodeBackup(payload);
      final file = await _writeFile(
        'paisabackup_${_timestamp()}.json',
        encoded,
      );
      await _shareFile(
        file,
        text:
            'PaisaTrack backup. Keep this file safe — restoring it replaces '
            'all data on the device with this copy.',
      );
      _toast('Backup created.');
    });
  }

  Future<void> _restoreBackup() async {
    await _run(() async {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Choose a PaisaTrack backup',
        type: FileType.custom,
        allowedExtensions: const ['json', 'txt'],
      );
      if (picked == null) return; // User cancelled.

      final file = File(picked.path!);
      if (!await file.exists()) {
        throw const BackupValidationException(
          'The selected file could not be read.',
        );
      }
      final source = await file.readAsString();

      final service = ref.read(backupServiceProvider);
      final summary = service.validate(source);

      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Restore this backup?'),
          content: Text(
            'This replaces EVERYTHING currently in PaisaTrack with the '
            'backup taken on ${_backupDate(source)}.\n\n'
            'Transactions: ${summary.transactions}\n'
            'Categories: ${summary.categories}\n'
            'Budgets: ${summary.budgets}\n'
            'Recurring rules: ${summary.recurringRules}\n'
            'Opening balance: ${AppMoney.format(summary.openingBalancePaise, showPaise: false)}\n\n'
            'The restore either completes fully or not at all. This cannot be '
            'undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('restore_confirm_button'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.expense,
                foregroundColor: AppColors.onPrimary,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;

      await service.restore(source);
      ref.read(financialDataRevisionProvider.notifier).markChanged();
      _toast(
        'Backup restored: ${summary.transactions} transactions loaded.',
      );
    });
  }

  String _backupDate(String source) {
    final match = RegExp(
      r'"created_at"\s*:\s*"([^"]+)"',
    ).firstMatch(source);
    if (match == null) return 'an earlier date';
    final raw = match.group(1)!;
    try {
      final parsed = DateTime.parse(raw).toLocal();
      return AppDate.formatForDisplay(AppDate.ymd(parsed));
    } catch (_) {
      return 'an earlier date';
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final monthKey = AppDate.monthKeyFromDate(ref.watch(selectedMonthProvider));

    return Scaffold(
      appBar: AppBar(title: const Text('Export & backup')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.xxl,
          ),
          children: [
            Text(
              'Everything stays on this device. Exports are shared through '
              'your usual Android share sheet.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(
              title: 'CSV export',
              subtitle: 'Spreadsheet-ready transaction lists',
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    key: const Key('export_csv_month'),
                    onPressed: _busy
                        ? null
                        : () => _exportCsv('month'),
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text('Export $monthKey'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    key: const Key('export_csv_range'),
                    onPressed: _busy ? null : () => _exportCsv('range'),
                    icon: const Icon(Icons.date_range_rounded),
                    label: const Text('Export last month → today'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    key: const Key('export_csv_custom'),
                    onPressed: _busy ? null : _exportCsvCustom,
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('Export custom date range'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    key: const Key('export_csv_all'),
                    onPressed: _busy ? null : () => _exportCsv('all'),
                    icon: const Icon(Icons.file_download_rounded),
                    label: const Text('Export all transactions'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Columns: id, type, amount (paise and rupees), currency, '
                    'title, category, notes, person, payment method, '
                    'transaction date, created and updated timestamps. '
                    'Commas, quotes and multiline notes are escaped.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(
              title: 'JSON backup',
              subtitle: 'Full copy of your local database',
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    key: const Key('create_backup_button'),
                    onPressed: _busy ? null : _createBackup,
                    icon: const Icon(Icons.backup_rounded),
                    label: const Text('Create backup'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    key: const Key('restore_backup_button'),
                    onPressed: _busy ? null : _restoreBackup,
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text('Restore from backup'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'A backup contains transactions, categories, budgets, '
                    'recurring rules, app settings and your opening balance, '
                    'plus a backup version for safety checks. Restoring '
                    'validates the file first and replaces your data in a '
                    'single transaction — it either succeeds completely or '
                    'leaves everything untouched.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppCard(
              child: Row(
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 18,
                    color: AppColors.income,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'No internet permission is used — exports are handled '
                      'entirely on this device.',
                      style: textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
