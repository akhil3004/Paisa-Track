import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../shared/models/transaction_type.dart';
import '../../../shared/providers/app_providers.dart';
import '../../categories/providers/category_providers.dart';
import '../../transactions/widgets/category_picker.dart';
import '../models/recurring_rule.dart';
import '../providers/recurring_providers.dart';

const List<String> _paymentMethods = <String>[
  'UPI',
  'Cash',
  'Card',
  'Bank transfer',
  'Wallet',
  'Other',
];

class RecurringFormScreen extends ConsumerStatefulWidget {
  const RecurringFormScreen({super.key, this.ruleId});

  final String? ruleId;

  bool get isEditing => ruleId != null;

  @override
  ConsumerState<RecurringFormScreen> createState() =>
      _RecurringFormScreenState();
}

class _RecurringFormScreenState extends ConsumerState<RecurringFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _titleController = TextEditingController();
  final _personController = TextEditingController();
  final _notesController = TextEditingController();

  TransactionType _type = TransactionType.expense;
  String? _categoryId;
  String? _paymentMethod;
  RecurringFrequency _frequency = RecurringFrequency.monthly;
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  bool _loading = false;
  String? _loadError;
  bool _saving = false;
  bool _showCategoryError = false;

  @override
  void initState() {
    super.initState();
    final id = widget.ruleId;
    if (id != null) {
      _loading = true;
      _loadRule(id);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    _personController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadRule(String id) async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final rule = await ref.read(recurringRepositoryProvider).getById(id);
      if (!mounted) return;
      if (rule == null) {
        setState(() {
          _loading = false;
          _loadError = 'This recurring rule no longer exists.';
        });
        return;
      }
      _populate(rule);
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Could not load this rule. Please try again.';
      });
    }
  }

  void _populate(RecurringRule rule) {
    _amountController.text = AppMoney.formatForInput(rule.amountPaise);
    _titleController.text = rule.title;
    _personController.text = rule.personName ?? '';
    _notesController.text = rule.notes ?? '';
    _type = rule.type;
    _categoryId = rule.categoryId;
    _paymentMethod = rule.paymentMethod;
    _frequency = rule.frequency;
    _startDate = AppDate.parseYmd(rule.startDate);
    _endDate = rule.endDate == null ? null : AppDate.parseYmd(rule.endDate!);
    _showCategoryError = false;
  }

  void _changeType(TransactionType type) {
    if (_type == type) return;
    setState(() {
      _type = type;
      _categoryId = null;
      _showCategoryError = false;
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : (_endDate ?? _startDate),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: isStart ? 'Start date' : 'End date',
    );
    if (picked == null || !mounted) return;
    final date = DateTime(picked.year, picked.month, picked.day);
    setState(() {
      if (isStart) {
        _startDate = date;
        if (_endDate != null && _endDate!.isBefore(date)) {
          _endDate = date;
        }
      } else {
        _endDate = date;
      }
    });
  }

  void _clearEndDate() {
    setState(() => _endDate = null);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;
    final categoryValid = _categoryId != null;
    if (!categoryValid) {
      setState(() => _showCategoryError = true);
    }
    if (!formValid || !categoryValid) return;

    final amountPaise = AppMoney.tryParseToPaise(_amountController.text);
    if (amountPaise == null) return;

    final draft = RecurringRuleDraft(
      type: _type,
      amountPaise: amountPaise,
      title: _titleController.text,
      notes: _notesController.text,
      personName: _personController.text,
      categoryId: _categoryId!,
      paymentMethod: _paymentMethod,
      frequency: _frequency,
      startDate: AppDate.ymd(_startDate),
      endDate: _endDate == null ? null : AppDate.ymd(_endDate!),
    );

    setState(() => _saving = true);
    try {
      final repository = ref.read(recurringRepositoryProvider);
      if (widget.isEditing) {
        await repository.update(widget.ruleId!, draft);
      } else {
        await repository.create(draft);
      }
      // Record anything already due for the new/updated schedule.
      final created = await repository.generateDue();
      if (!mounted) return;

      ref.read(recurringRevisionProvider.notifier).markChanged();
      if (created > 0) {
        ref.read(financialDataRevisionProvider.notifier).markChanged();
      }
      _showMessage(
        widget.isEditing ? 'Recurring rule updated.' : 'Recurring rule added.',
      );
      _closeIfPossible();
    } catch (_) {
      if (!mounted) return;
      _showMessage(
        'Could not ${widget.isEditing ? 'update' : 'save'} this rule. '
        'Please try again.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.expense : null,
        ),
      );
  }

  void _closeIfPossible() {
    if (context.canPop()) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Edit recurring rule' : 'New recurring rule',
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
          : _loadError != null
          ? _LoadError(
              message: _loadError!,
              onRetry: () => _loadRule(widget.ruleId!),
            )
          : _buildForm(context, busy: busy),
    );
  }

  Widget _buildForm(BuildContext context, {required bool busy}) {
    final categories = ref.watch(categoriesProvider);

    return Column(
      children: [
        Expanded(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              children: [
                SegmentedButton<TransactionType>(
                  segments: const [
                    ButtonSegment<TransactionType>(
                      value: TransactionType.expense,
                      label: Text('Expense'),
                      icon: Icon(Icons.arrow_upward_rounded),
                    ),
                    ButtonSegment<TransactionType>(
                      value: TransactionType.income,
                      label: Text('Income'),
                      icon: Icon(Icons.arrow_downward_rounded),
                    ),
                  ],
                  selected: <TransactionType>{_type},
                  showSelectedIcon: false,
                  onSelectionChanged: busy
                      ? null
                      : (selection) => _changeType(selection.first),
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith((states) {
                      if (!states.contains(WidgetState.selected)) {
                        return AppColors.backgroundSecondary;
                      }
                      return _type.isExpense
                          ? AppColors.expense.withValues(alpha: 0.16)
                          : AppColors.income.withValues(alpha: 0.16);
                    }),
                    foregroundColor: WidgetStateProperty.resolveWith((states) {
                      if (!states.contains(WidgetState.selected)) {
                        return AppColors.textSecondary;
                      }
                      return _type.isExpense
                          ? AppColors.expense
                          : AppColors.income;
                    }),
                    side: WidgetStatePropertyAll(
                      BorderSide(
                        color: _type.isExpense
                            ? AppColors.expense.withValues(alpha: 0.4)
                            : AppColors.income.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        key: const Key('recurring_amount_field'),
                        controller: _amountController,
                        enabled: !busy,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.next,
                        style: Theme.of(context).textTheme.headlineMedium,
                        decoration: const InputDecoration(
                          labelText: 'Amount',
                          hintText: '0.00',
                          prefixText: '${AppMoney.symbol} ',
                          prefixStyle: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              AppMoney.tryParseToPaise(value) == null) {
                            return 'Enter a valid amount greater than zero';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        key: const Key('recurring_title_field'),
                        controller: _titleController,
                        enabled: !busy,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Title',
                          hintText: 'Rent, Salary, Gym fee…',
                          counterText: '',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter a title';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: 'Schedule',
                        subtitle: 'How often this entry should be recorded',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final frequency in RecurringFrequency.values)
                            ChoiceChip(
                              key: Key('recurring_frequency_${frequency.name}'),
                              label: Text(frequency.label),
                              selected: _frequency == frequency,
                              showCheckmark: false,
                              onSelected: busy
                                  ? null
                                  : (_) =>
                                        setState(() => _frequency = frequency),
                              labelStyle: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: _frequency == frequency
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                              backgroundColor: AppColors.backgroundSecondary,
                              selectedColor: AppColors.primary.withValues(
                                alpha: 0.16,
                              ),
                              side: BorderSide(
                                color: _frequency == frequency
                                    ? AppColors.primary.withValues(alpha: 0.6)
                                    : AppColors.divider,
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(999),
                                ),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      InkWell(
                        key: const Key('recurring_start_field'),
                        onTap: busy ? null : () => _pickDate(isStart: true),
                        borderRadius: BorderRadius.circular(AppRadii.medium),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Start date',
                            prefixIcon: Icon(Icons.play_arrow_rounded),
                            suffixIcon: Icon(Icons.edit_calendar_rounded),
                          ),
                          child: Text(
                            AppDate.formatForDisplay(AppDate.ymd(_startDate)),
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      InkWell(
                        key: const Key('recurring_end_field'),
                        onTap: busy ? null : () => _pickDate(isStart: false),
                        borderRadius: BorderRadius.circular(AppRadii.medium),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'End date (optional)',
                            prefixIcon: const Icon(Icons.stop_rounded),
                            suffixIcon: _endDate == null
                                ? const Icon(Icons.edit_calendar_rounded)
                                : IconButton(
                                    tooltip: 'Clear end date',
                                    onPressed: busy ? null : _clearEndDate,
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                          ),
                          child: Text(
                            _endDate == null
                                ? 'Runs until you pause or delete it'
                                : AppDate.formatForDisplay(
                                    AppDate.ymd(_endDate!),
                                  ),
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionHeader(
                        title: _type.isExpense
                            ? 'Expense category'
                            : 'Income category',
                        subtitle: 'Used for every generated transaction',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      categories.when(
                        loading: () =>
                            const LinearProgressIndicator(minHeight: 5),
                        error: (error, stackTrace) => Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Could not load categories.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(categoriesProvider),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                        data: (allCategories) {
                          final filtered = allCategories
                              .where((category) => category.type == _type)
                              .toList(growable: false);
                          if (filtered.isEmpty) {
                            return Text(
                              'No ${_type.label.toLowerCase()} categories are available.',
                              style: Theme.of(context).textTheme.bodySmall,
                            );
                          }
                          return CategoryPicker(
                            categories: filtered,
                            selectedId: _categoryId,
                            onSelected: (id) => setState(() {
                              _categoryId = id;
                              _showCategoryError = false;
                            }),
                          );
                        },
                      ),
                      if (_showCategoryError) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Choose a category',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.expense),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        title: 'Details',
                        subtitle: 'Optional context for generated entries',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        key: const Key('recurring_person_field'),
                        controller: _personController,
                        enabled: !busy,
                        maxLength: 60,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Person',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Payment method',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final method in _paymentMethods)
                            ChoiceChip(
                              label: Text(method),
                              selected: _paymentMethod == method,
                              showCheckmark: false,
                              onSelected: busy
                                  ? null
                                  : (selected) => setState(
                                        () => _paymentMethod = selected
                                            ? method
                                            : null,
                                      ),
                              labelStyle: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: _paymentMethod == method
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                              backgroundColor: AppColors.backgroundSecondary,
                              selectedColor: AppColors.primary.withValues(
                                alpha: 0.16,
                              ),
                              side: BorderSide(
                                color: _paymentMethod == method
                                    ? AppColors.primary.withValues(alpha: 0.6)
                                    : AppColors.divider,
                              ),
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(999),
                                ),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        key: const Key('recurring_notes_field'),
                        controller: _notesController,
                        enabled: !busy,
                        maxLength: 240,
                        minLines: 2,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Notes',
                          alignLabelWithHint: true,
                          counterText: '',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.md,
            ),
            child: FilledButton.icon(
              key: const Key('recurring_save_button'),
              onPressed: busy ? null : _save,
              icon: busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.onPrimary,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(
                busy
                    ? 'Saving…'
                    : widget.isEditing
                    ? 'Save changes'
                    : 'Save rule',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Center(
          child: AppCard(
            child: EmptyState(
              title: 'Unable to open rule',
              message: message,
              icon: Icons.warning_amber_rounded,
              actionLabel: 'Try again',
              onAction: onRetry,
            ),
          ),
        ),
      ),
    );
  }
}
