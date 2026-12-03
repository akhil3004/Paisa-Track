import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../providers/settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(appStatsProvider);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          AppSpacing.xxl,
        ),
        children: [
          Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 2),
          Text(
            'Data, backup and app preferences.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xl),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'Local database',
                  subtitle: '100% offline • No cloud sync',
                ),
                const SizedBox(height: AppSpacing.lg),
                stats.when(
                  loading: () => const LinearProgressIndicator(minHeight: 5),
                  error: (error, stackTrace) => Text(
                    'Could not read database metadata.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  data: (data) => Column(
                    children: [
                      _InfoRow(
                        label: 'Transactions',
                        value: '${data.transactionCount}',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _InfoRow(
                        label: 'Categories',
                        value: '${data.categoryCount}',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _InfoRow(label: 'Budgets', value: '${data.budgetCount}'),
                      const SizedBox(height: AppSpacing.sm),
                      _InfoRow(
                        label: 'Recurring rules',
                        value: '${data.recurringRuleCount}',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _InfoRow(
                        label: 'Schema version',
                        value: '${data.schemaVersion}',
                      ),
                      if (data.earliestTransactionDate != null &&
                          data.latestTransactionDate != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        _InfoRow(
                          label: 'Transaction range',
                          value:
                              '${data.earliestTransactionDate}  →  ${data.latestTransactionDate}',
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(
            title: 'Tools',
            subtitle: 'Recurring rules, export and backup',
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  key: const Key('settings_recurring_tile'),
                  leading: const Icon(Icons.repeat_rounded),
                  title: const Text('Recurring transactions'),
                  subtitle: const Text('Rent, EMI, salary, subscriptions'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/recurring'),
                ),
                const Divider(height: 1, indent: AppSpacing.xl),
                ListTile(
                  key: const Key('settings_export_tile'),
                  leading: const Icon(Icons.ios_share_rounded),
                  title: const Text('Export & backup'),
                  subtitle: const Text('CSV export and JSON restore'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/export'),
                ),
                const Divider(height: 1, indent: AppSpacing.xl),
                ListTile(
                  key: const Key('settings_calendar_tile'),
                  leading: const Icon(Icons.calendar_month_rounded),
                  title: const Text('Calendar'),
                  subtitle: const Text('Daily totals and quick entry'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/calendar'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Preferences',
                  subtitle: 'Applied to every screen',
                ),
                SizedBox(height: AppSpacing.lg),
                _InfoRow(label: 'Currency', value: 'Indian Rupee (₹)'),
                SizedBox(height: AppSpacing.sm),
                _InfoRow(label: 'Theme', value: 'Dark'),
                SizedBox(height: AppSpacing.sm),
                _InfoRow(label: 'Storage', value: 'Local SQLite'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'About PaisaTrack',
                  subtitle: 'Version 1.0.0',
                ),
                SizedBox(height: AppSpacing.lg),
                Text(
                  'PaisaTrack keeps your expenses, income and budgets entirely '
                  'on this device. There is no account, no cloud sync, no '
                  'tracking and no internet requirement.',
                ),
                SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 16,
                      color: AppColors.income,
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Works completely offline',
                        style: TextStyle(
                          color: AppColors.income,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: textTheme.titleSmall?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
