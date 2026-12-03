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
import '../models/transaction.dart';
import '../models/transaction_draft.dart';
import '../providers/transaction_providers.dart';
import '../widgets/category_picker.dart';

const List<String> _paymentMethods = <String>[
  'UPI',
  'Cash',
  'Card',
  'Bank transfer',
  'Wallet',
  'Other',
];

class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({
    super.key,
    this.transactionId,
    this.initialDate,
    this.initialType,
  });

  final String? transactionId;
  final String? initialDate;
  final TransactionType? initialType;

  bool get isEditing => transactionId != null;

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _titleController = TextEditingController();
  final _personController = TextEditingController();
  final _notesController = TextEditingController();

  TransactionType _type = TransactionType.expense;
  String? _categoryId;
  String? _paymentMethod;
  DateTime _date = DateTime.now();
  bool _loading = false;
  String? _loadError;
  bool _saving = false;
  bool _deleting = false;
  bool _showCategoryError = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialType != null) {
      _type = widget.initialType!;
    }
    final initialDate = widget.initialDate;
    if (initialDate != null && AppDate.isValidYmd(initialDate)) {
      _date = AppDate.parseYmd(initialDate);
    }
    final id = widget.transactionId;
    if (id != null) {
      _loading = true;
      _loadTransaction(id);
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

  Future<void> _loadTransaction(String id) async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final transaction = await ref
          .read(transactionRepositoryProvider)
          .getById(id);
      if (!mounted) return;
      if (transaction == null) {
        setState(() {
          _loading = false;
          _loadError = 'This transaction no longer exists.';
        });
        return;
      }
      _populate(transaction);
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Could not load this transaction. Please try again.';
      });
    }
  }

  void _populate(Transaction transaction) {
    _amountController.text = AppMoney.formatForInput(transaction.amountPaise);
    _titleController.text = transaction.title;
    _personController.text = transaction.personName ?? '';
    _notesController.text = transaction.notes ?? '';
    _type = transaction.type;
    _categoryId = transaction.categoryId;
    _paymentMethod = transaction.paymentMethod;
    _date = AppDate.parseYmd(transaction.transactionDate);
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

  void _selectCategory(String categoryId) {
    setState(() {
      _categoryId = categoryId;
      _showCategoryError = false;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Transaction date',
    );
    if (picked != null && mounted) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day));
    }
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

    final draft = TransactionDraft(
      type: _type,
      amountPaise: amountPaise,
      title: _titleController.text,
      notes: _notesController.text,
      personName: _personController.text,
      categoryId: _categoryId!,
      paymentMethod: _paymentMethod,
      transactionDate: AppDate.ymd(_date),
    );

    setState(() => _saving = true);
    try {
      final repository = ref.read(transactionRepositoryProvider);
      if (widget.isEditing) {
        await repository.update(widget.transactionId!, draft);
      } else {
        await repository.create(draft);
      }
      if (!mounted) return;

      ref.read(financialDataRevisionProvider.notifier).markChanged();
      ref.read(selectedMonthProvider.notifier).setMonth(_date);
      _showMessage(
        widget.isEditing ? 'Transaction updated.' : '${_type.label} added.',
      );
      _closeIfPossible();
    } catch (_) {
      if (!mounted) return;
      _showMessage(
        'Could not ${widget.isEditing ? 'update' : 'save'} this transaction. '
        'Please try again.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: const Text(
          'This entry will be permanently removed from this device. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expense,
              foregroundColor: AppColors.onPrimary,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      final deleted = await ref
          .read(transactionRepositoryProvider)
          .delete(widget.transactionId!);
      if (!deleted) {
        throw StateError('Transaction was not found.');
      }
      if (!mounted) return;
      ref.read(financialDataRevisionProvider.notifier).markChanged();
      _showMessage('Transaction deleted.');
      _closeIfPossible();
    } catch (_) {
      if (!mounted) return;
      _showMessage(
        'Could not delete this transaction. Please try again.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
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
    final busy = _saving || _deleting;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit transaction' : 'New transaction'),
        actions: [
          if (widget.isEditing)
            IconButton(
              key: const Key('transaction_delete_button'),
              tooltip: 'Delete transaction',
              onPressed: busy ? null : _confirmDelete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.expense,
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
          : _loadError != null
          ? _LoadError(
              message: _loadError!,
              onRetry: () => _loadTransaction(widget.transactionId!),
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
              key: const Key('transaction_form_scroll'),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              children: [
                _TypeSelector(
                  selected: _type,
                  enabled: !busy,
                  onChanged: _changeType,
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        key: const Key('transaction_amount_field'),
                        controller: _amountController,
                        enabled: !busy,
                        autofocus: !widget.isEditing,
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
                        key: const Key('transaction_title_field'),
                        controller: _titleController,
                        enabled: !busy,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Title',
                          hintText: 'What was this for?',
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
                        title: _type.isExpense
                            ? 'Expense category'
                            : 'Income category',
                        subtitle: 'Choose the category this entry belongs to',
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
                              'No ${_type.label.toLowerCase()} categories are '
                              'available.',
                              style: Theme.of(context).textTheme.bodySmall,
                            );
                          }
                          return CategoryPicker(
                            categories: filtered,
                            selectedId: _categoryId,
                            onSelected: _selectCategory,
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
                        title: 'Date and payment',
                        subtitle: 'Backdated entries are fully supported',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      InkWell(
                        key: const Key('transaction_date_field'),
                        onTap: busy ? null : _pickDate,
                        borderRadius: BorderRadius.circular(AppRadii.medium),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Date',
                            prefixIcon: Icon(Icons.calendar_today_rounded),
                            suffixIcon: Icon(Icons.edit_calendar_rounded),
                          ),
                          child: Text(
                            _dateLabel(),
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Payment method (optional)',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _PaymentMethodPicker(
                        selected: _paymentMethod,
                        methods: _visiblePaymentMethods,
                        enabled: !busy,
                        onSelected: (method) {
                          setState(() => _paymentMethod = method);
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
                      const SectionHeader(
                        title: 'More details',
                        subtitle: 'Optional context for this entry',
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        key: const Key('transaction_person_field'),
                        controller: _personController,
                        enabled: !busy,
                        maxLength: 60,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Person',
                          hintText: 'Who was this with?',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        key: const Key('transaction_notes_field'),
                        controller: _notesController,
                        enabled: !busy,
                        maxLength: 240,
                        minLines: 3,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Notes',
                          hintText: 'Anything worth remembering?',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _SaveBar(busy: busy, isEditing: widget.isEditing, onPressed: _save),
      ],
    );
  }

  String _dateLabel() {
    final formatted = AppDate.formatForDisplay(AppDate.ymd(_date));
    if (AppDate.ymd(_date) == AppDate.today()) {
      return '$formatted  ·  Today';
    }
    return formatted;
  }

  List<String> get _visiblePaymentMethods {
    final selected = _paymentMethod;
    if (selected == null ||
        selected.isEmpty ||
        _paymentMethods.contains(selected)) {
      return _paymentMethods;
    }
    return [..._paymentMethods, selected];
  }
}

class _TypeSelector extends StatelessWidget {
  const _TypeSelector({
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  final TransactionType selected;
  final bool enabled;
  final ValueChanged<TransactionType> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<TransactionType>(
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
      selected: <TransactionType>{selected},
      showSelectedIcon: false,
      onSelectionChanged: enabled
          ? (selection) => onChanged(selection.first)
          : null,
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (!states.contains(WidgetState.selected)) {
            return AppColors.backgroundSecondary;
          }
          return selected.isExpense
              ? AppColors.expense.withValues(alpha: 0.16)
              : AppColors.income.withValues(alpha: 0.16);
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (!states.contains(WidgetState.selected)) {
            return AppColors.textSecondary;
          }
          return selected.isExpense ? AppColors.expense : AppColors.income;
        }),
        side: WidgetStatePropertyAll(
          BorderSide(
            color: selected.isExpense
                ? AppColors.expense.withValues(alpha: 0.4)
                : AppColors.income.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}

class _PaymentMethodPicker extends StatelessWidget {
  const _PaymentMethodPicker({
    required this.selected,
    required this.methods,
    required this.enabled,
    required this.onSelected,
  });

  final String? selected;
  final List<String> methods;
  final bool enabled;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final method in methods)
          ChoiceChip(
            label: Text(method),
            selected: selected == method,
            showCheckmark: false,
            onSelected: enabled
                ? (isSelected) => onSelected(isSelected ? method : null)
                : null,
            labelStyle: textTheme.labelMedium?.copyWith(
              color: selected == method
                  ? AppColors.primary
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
            backgroundColor: AppColors.backgroundSecondary,
            selectedColor: AppColors.primary.withValues(alpha: 0.16),
            side: BorderSide(
              color: selected == method
                  ? AppColors.primary.withValues(alpha: 0.6)
                  : AppColors.divider,
            ),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(999)),
            ),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.busy,
    required this.isEditing,
    required this.onPressed,
  });

  final bool busy;
  final bool isEditing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          key: const Key('transaction_save_button'),
          onPressed: busy ? null : onPressed,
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
                : isEditing
                ? 'Save changes'
                : 'Save transaction',
          ),
        ),
      ),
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
              title: 'Unable to open transaction',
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
