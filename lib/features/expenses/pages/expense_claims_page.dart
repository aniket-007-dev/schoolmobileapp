import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/features/expenses/bloc/expense_claims_cubit.dart';
import 'package:school_erp_app/features/expenses/data/expense_models.dart';
import 'package:school_erp_app/features/expenses/repository/expense_repository.dart';

String _formatInr(double value) {
  final rounded = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return '₹$rounded';
}

class ExpenseClaimsPage extends StatelessWidget {
  const ExpenseClaimsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ExpenseClaimsCubit(
        context.read<ExpenseRepository>(),
        context.read<AuthSessionCubit>(),
      )..load(),
      child: const _ExpenseClaimsView(),
    );
  }
}

class _ExpenseClaimsView extends StatefulWidget {
  const _ExpenseClaimsView();

  @override
  State<_ExpenseClaimsView> createState() => _ExpenseClaimsViewState();
}

class _ExpenseClaimsViewState extends State<_ExpenseClaimsView> {
  final _searchCtrl = TextEditingController();

  static const _statusFilters = [
    (key: 'ALL', label: 'All'),
    (key: 'DRAFT', label: 'Draft'),
    (key: 'SUBMITTED', label: 'Submitted'),
    (key: 'APPROVED', label: 'Approved'),
    (key: 'REJECTED', label: 'Rejected'),
    (key: 'PAID', label: 'Paid'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openForm(
    BuildContext context,
    ExpenseClaimsState state, {
    ExpenseClaimRecord? existing,
  }) async {
    final cubit = context.read<ExpenseClaimsCubit>();
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: _ExpenseClaimFormSheet(
          options: state.options,
          existing: existing,
        ),
      ),
    );
    if (saved != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(saved)));
    }
  }

  Future<void> _openDetails(
    BuildContext context,
    ExpenseClaimsState state,
    ExpenseClaimRecord item,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => _ExpenseClaimDetailSheet(
        item: item,
        options: state.options,
        onEdit: item.isEditable
            ? () {
                Navigator.pop(sheetCtx);
                _openForm(context, state, existing: item);
              }
            : null,
        onSubmit: item.isDraft
            ? () {
                Navigator.pop(sheetCtx);
                _confirmSubmit(context, item);
              }
            : null,
        onDelete: item.isDraft
            ? () {
                Navigator.pop(sheetCtx);
                _confirmDelete(context, item);
              }
            : null,
      ),
    );
  }

  Future<void> _confirmSubmit(BuildContext context, ExpenseClaimRecord item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit expense claim?'),
        content: Text(
          'Submit "${item.title}" (${_formatInr(item.amount)}) for approval?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = await context.read<ExpenseClaimsCubit>().submitClaim(item.id);
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Expense claim submitted for approval.')),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context, ExpenseClaimRecord item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete draft claim?'),
        content: Text('Delete "${item.title}" (${item.claimNumber})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = await context.read<ExpenseClaimsCubit>().deleteClaim(item.id);
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft claim deleted.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return BlocConsumer<ExpenseClaimsCubit, ExpenseClaimsState>(
      listenWhen: (prev, next) =>
          prev.actionError != next.actionError && next.actionError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(state.actionError!)),
        );
      },
      builder: (context, state) {
        final cubit = context.read<ExpenseClaimsCubit>();
        final canClaim = state.capabilities.canClaim || state.options.capabilities.canClaim;

        return Scaffold(
          appBar: AppBar(
            title: const Text('My Expense Claims'),
            actions: [
              IconButton(
                tooltip: 'Refresh claims',
                icon: const Icon(Icons.refresh),
                onPressed: state.loading ? null : () => cubit.load(refreshOptions: true),
              ),
            ],
          ),
          floatingActionButton: Padding(
            padding: EdgeInsets.only(bottom: bottomInset > 0 ? 8 : 0),
            child: canClaim
                ? FloatingActionButton.extended(
                    onPressed: state.busy ? null : () => _openForm(context, state),
                    icon: const Icon(Icons.add),
                    label: const Text('New Claim'),
                  )
                : null,
          ),
          body: RefreshIndicator(
            onRefresh: () => cubit.load(refreshOptions: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 12, 16, 96 + bottomInset),
              children: [
                if (state.busy) const LinearProgressIndicator(),
                _SummaryStrip(summary: state.summary),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (value) => cubit.load(search: value),
                  decoration: InputDecoration(
                    hintText: 'Search my claims by title, ID or merchant',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                              cubit.load(search: '');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: theme.brightness == Brightness.dark
                        ? colors.surfaceContainerHigh
                        : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in _statusFilters) ...[
                        ChoiceChip(
                          label: Text(
                            state.summary.countsByStatus[filter.key] != null
                                ? '${filter.label} (${state.summary.countsByStatus[filter.key]})'
                                : filter.label,
                          ),
                          selected: state.statusFilter == filter.key,
                          onSelected: (_) => cubit.load(statusFilter: filter.key),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (state.loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.error != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(Icons.error_outline, color: colors.error, size: 32),
                          const SizedBox(height: 8),
                          Text(state.error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => cubit.load(refreshOptions: true),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (state.items.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 38, color: colors.onSurfaceVariant),
                          const SizedBox(height: 10),
                          Text(
                            'No expense claims found',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Only your own expense claims appear here. Tap New Claim to file a reimbursement.',
                            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (final item in state.items) ...[
                    _ExpenseClaimCard(
                      item: item,
                      categoryLabel: state.options.labelForCategory(item.category),
                      onTap: () => _openDetails(context, state, item),
                      onEdit: item.isEditable
                          ? () => _openForm(context, state, existing: item)
                          : null,
                      onSubmit: item.isDraft ? () => _confirmSubmit(context, item) : null,
                      onDelete: item.isDraft ? () => _confirmDelete(context, item) : null,
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.summary});

  final ExpenseClaimSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: _SummaryTile(
            label: 'Awaiting',
            amount: _formatInr(summary.awaitingApprovalAmount),
            count: '${summary.awaitingApprovalCount} claims',
            background: colors.tertiaryContainer,
            foreground: colors.onTertiaryContainer,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryTile(
            label: 'Approved',
            amount: _formatInr(summary.approvedUnpaidAmount),
            count: '${summary.approvedUnpaidCount} unpaid',
            background: colors.primaryContainer,
            foreground: colors.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _SummaryTile(
            label: 'Paid',
            amount: _formatInr(summary.reimbursedAmount),
            count: '${summary.reimbursedCount} settled',
            background: colors.secondaryContainer,
            foreground: colors.onSecondaryContainer,
          ),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.amount,
    required this.count,
    required this.background,
    required this.foreground,
  });

  final String label;
  final String amount;
  final String count;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.labelSmall?.copyWith(color: foreground.withValues(alpha: 0.8))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: text.titleMedium?.copyWith(color: foreground, fontWeight: FontWeight.w800),
            ),
          ),
          Text(count, style: text.labelSmall?.copyWith(color: foreground.withValues(alpha: 0.85))),
        ],
      ),
    );
  }
}

class _ExpenseClaimCard extends StatelessWidget {
  const _ExpenseClaimCard({
    required this.item,
    required this.categoryLabel,
    required this.onTap,
    this.onEdit,
    this.onSubmit,
    this.onDelete,
  });

  final ExpenseClaimRecord item;
  final String categoryLabel;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onSubmit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final badge = _statusStyle(item.status, colors);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.claimNumber,
                          style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.title,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badge.bg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: badge.fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$categoryLabel · ${item.expenseDate}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ),
                  Text(
                    _formatInr(item.amount),
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              if (item.isRejected && item.rejectionReason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Rejected: ${item.rejectionReason}',
                  style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
                ),
              ],
              if (onEdit != null || onSubmit != null || onDelete != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (onEdit != null)
                      OutlinedButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: Text(item.isRejected ? 'Edit & Resubmit' : 'Edit'),
                      ),
                    if (onSubmit != null)
                      FilledButton.tonalIcon(
                        onPressed: onSubmit,
                        icon: const Icon(Icons.send_outlined, size: 16),
                        label: const Text('Submit'),
                      ),
                    if (onDelete != null)
                      TextButton.icon(
                        onPressed: onDelete,
                        icon: Icon(Icons.delete_outline, size: 16, color: colors.error),
                        label: Text('Delete', style: TextStyle(color: colors.error)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ExpenseClaimDetailSheet extends StatelessWidget {
  const _ExpenseClaimDetailSheet({
    required this.item,
    required this.options,
    this.onEdit,
    this.onSubmit,
    this.onDelete,
  });

  final ExpenseClaimRecord item;
  final ExpenseOptionsData options;
  final VoidCallback? onEdit;
  final VoidCallback? onSubmit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final badge = _statusStyle(item.status, colors);

    Widget detailRow(String label, String value) {
      if (value.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 118,
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
            Expanded(
              child: Text(value, style: theme.textTheme.bodyMedium),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.claimNumber, style: theme.textTheme.labelMedium),
                      Text(
                        item.title,
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                Chip(
                  backgroundColor: badge.bg,
                  side: BorderSide.none,
                  label: Text(
                    badge.label,
                    style: TextStyle(color: badge.fg, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _formatInr(item.amount),
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const Divider(height: 24),
            detailRow('Category', options.labelForCategory(item.category)),
            detailRow('Expense Date', item.expenseDate),
            detailRow('Payment Mode', options.labelForPaymentMode(item.paymentMode)),
            detailRow('Branch', item.locationName),
            detailRow('Merchant', item.merchantName),
            detailRow('Receipt No.', item.receiptNumber),
            detailRow('Receipt Link', item.receiptUrl),
            detailRow('Description', item.description),
            detailRow('Submitted On', item.submittedAt),
            detailRow('Reviewed By', item.reviewedByName),
            detailRow('Review Note', item.reviewNote),
            if (item.rejectionReason.isNotEmpty)
              detailRow('Rejection', item.rejectionReason),
            if (item.reimbursementMethod.isNotEmpty)
              detailRow(
                'Reimbursed Via',
                options.labelForReimbursementMethod(item.reimbursementMethod),
              ),
            detailRow('Reference', item.reimbursementRef),
            detailRow('Paid On', item.reimbursedAt),
            if (onEdit != null || onSubmit != null || onDelete != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onEdit != null)
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(item.isRejected ? 'Edit & Resubmit' : 'Edit Draft'),
                    ),
                  if (onSubmit != null)
                    FilledButton.icon(
                      onPressed: onSubmit,
                      icon: const Icon(Icons.send_outlined, size: 18),
                      label: const Text('Submit Claim'),
                    ),
                  if (onDelete != null)
                    TextButton.icon(
                      onPressed: onDelete,
                      icon: Icon(Icons.delete_outline, color: colors.error),
                      label: Text('Delete', style: TextStyle(color: colors.error)),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExpenseClaimFormSheet extends StatefulWidget {
  const _ExpenseClaimFormSheet({required this.options, this.existing});

  final ExpenseOptionsData options;
  final ExpenseClaimRecord? existing;

  @override
  State<_ExpenseClaimFormSheet> createState() => _ExpenseClaimFormSheetState();
}

class _ExpenseClaimFormSheetState extends State<_ExpenseClaimFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _merchantCtrl;
  late final TextEditingController _receiptNoCtrl;
  late final TextEditingController _receiptUrlCtrl;
  late final TextEditingController _descCtrl;

  late String _category;
  late String _paymentMode;
  late String _expenseDate;
  String? _locationId;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _amountCtrl = TextEditingController(text: e == null ? '' : e.amount.toString());
    _merchantCtrl = TextEditingController(text: e?.merchantName ?? '');
    _receiptNoCtrl = TextEditingController(text: e?.receiptNumber ?? '');
    _receiptUrlCtrl = TextEditingController(text: e?.receiptUrl ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');

    _category = e?.category ??
        (widget.options.categories.isNotEmpty ? widget.options.categories.first.value : 'OTHER');
    _paymentMode = e?.paymentMode ??
        (widget.options.paymentModes.isNotEmpty
            ? widget.options.paymentModes.first.value
            : 'PERSONAL_UPI');
    _expenseDate = e?.expenseDate.isNotEmpty == true
        ? e!.expenseDate
        : DateTime.now().toIso8601String().substring(0, 10);
    _locationId = e?.locationId.isNotEmpty == true
        ? e!.locationId
        : (widget.options.locations.isNotEmpty ? widget.options.locations.first.id : null);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _merchantCtrl.dispose();
    _receiptNoCtrl.dispose();
    _receiptUrlCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final current = DateTime.tryParse(_expenseDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(DateTime.now().year - 2),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _expenseDate =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _save({required bool submitNow}) async {
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    final parsedAmount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    setState(() => _submitting = true);
    final ok = await context.read<ExpenseClaimsCubit>().saveClaim(
          claimId: widget.existing?.id,
          title: _titleCtrl.text,
          category: _category,
          expenseDate: _expenseDate,
          amount: parsedAmount,
          paymentMode: _paymentMode,
          locationId: _locationId,
          merchantName: _merchantCtrl.text,
          receiptNumber: _receiptNoCtrl.text,
          receiptUrl: _receiptUrlCtrl.text,
          description: _descCtrl.text,
          submitNow: submitNow,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      Navigator.pop(
        context,
        submitNow ? 'Expense claim submitted for approval.' : 'Expense claim saved as draft.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories = widget.options.categories.isNotEmpty
        ? widget.options.categories
        : const [ExpenseOptionItem(value: 'OTHER', label: 'Other Out-of-Pocket Spend')];
    final modes = widget.options.paymentModes.isNotEmpty
        ? widget.options.paymentModes
        : const [ExpenseOptionItem(value: 'PERSONAL_UPI', label: 'Personal UPI')];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.existing == null ? 'New Expense Claim' : 'Edit Expense Claim',
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Title *',
                    hintText: 'e.g. Science lab glassware purchase',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().length < 3) {
                      return 'Title must be at least 3 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: categories.any((c) => c.value == _category)
                      ? _category
                      : categories.first.value,
                  decoration: const InputDecoration(
                    labelText: 'Category *',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final c in categories)
                      DropdownMenuItem(value: c.value, child: Text(c.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _category = value);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Amount (₹) *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final amt = double.tryParse((value ?? '').trim());
                          if (amt == null || amt <= 0) {
                            return 'Enter a valid amount';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Expense Date *',
                            border: OutlineInputBorder(),
                            suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                          ),
                          child: Text(_expenseDate),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: modes.any((m) => m.value == _paymentMode)
                      ? _paymentMode
                      : modes.first.value,
                  decoration: const InputDecoration(
                    labelText: 'Paid Using *',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final m in modes)
                      DropdownMenuItem(value: m.value, child: Text(m.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _paymentMode = value);
                  },
                ),
                if (widget.options.locations.length > 1) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: widget.options.locations.any((l) => l.id == _locationId)
                        ? _locationId
                        : widget.options.locations.first.id,
                    decoration: const InputDecoration(
                      labelText: 'Branch',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final loc in widget.options.locations)
                        DropdownMenuItem(value: loc.id, child: Text(loc.name)),
                    ],
                    onChanged: (value) => setState(() => _locationId = value),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _merchantCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Merchant / Vendor',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _receiptNoCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Receipt No.',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _receiptUrlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Receipt Link (Optional)',
                    hintText: 'https://...',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    if (text.isEmpty) return null;
                    final uri = Uri.tryParse(text);
                    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
                      return 'Enter a valid URL starting with https://';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description *',
                    hintText: 'Explain what this expense was for',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if ((value ?? '').trim().length < 5) {
                      return 'Provide at least 5 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _submitting ? null : () => _save(submitNow: false),
                        child: const Text('Save Draft'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: _submitting ? null : () => _save(submitNow: true),
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Submit Claim'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

({String label, Color bg, Color fg}) _statusStyle(String status, ColorScheme colors) {
  return switch (status) {
    'SUBMITTED' => (
        label: 'Submitted',
        bg: const Color(0xFFFDEEE0),
        fg: const Color(0xFF9C5123),
      ),
    'APPROVED' => (
        label: 'Approved',
        bg: const Color(0xFFE8F1FD),
        fg: const Color(0xFF245494),
      ),
    'PAID' => (
        label: 'Paid',
        bg: const Color(0xFFDDF1E4),
        fg: const Color(0xFF1D6242),
      ),
    'REJECTED' => (
        label: 'Rejected',
        bg: colors.errorContainer,
        fg: colors.onErrorContainer,
      ),
    _ => (
        label: 'Draft',
        bg: colors.surfaceContainerHighest,
        fg: colors.onSurfaceVariant,
      ),
  };
}
