import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/features/payroll/bloc/my_payroll_cubit.dart';
import 'package:school_erp_app/features/payroll/data/payroll_models.dart';
import 'package:school_erp_app/features/payroll/repository/payroll_repository.dart';

String _inr(double value) {
  final rounded = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return '₹$rounded';
}

String _shiftMonth(String period, int delta) {
  final parts = period.split('-');
  final year = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? DateTime.now().year;
  final month = int.tryParse(parts.length > 1 ? parts[1] : '') ?? DateTime.now().month;
  final shifted = DateTime(year, month + delta);
  return '${shifted.year.toString().padLeft(4, '0')}-${shifted.month.toString().padLeft(2, '0')}';
}

class MyPayrollPage extends StatelessWidget {
  const MyPayrollPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => MyPayrollCubit(
        context.read<PayrollRepository>(),
        context.read<AuthSessionCubit>(),
      )..load(),
      child: const _MyPayrollView(),
    );
  }
}

class _MyPayrollView extends StatefulWidget {
  const _MyPayrollView();

  @override
  State<_MyPayrollView> createState() => _MyPayrollViewState();
}

class _MyPayrollViewState extends State<_MyPayrollView> {
  String _tab = 'Payslips';

  Future<void> _openSlipDetails(BuildContext context, MyPayrollData data, PayslipRecord slip) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PayslipDetailSheet(school: data.school, slip: slip),
    );
  }

  Future<void> _openAdvanceSheet(BuildContext context, String period) async {
    final cubit = context.read<MyPayrollCubit>();
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: _AdvanceRequestSheet(defaultPeriod: period),
      ),
    );
    if (submitted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Advance request submitted for review.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return BlocConsumer<MyPayrollCubit, MyPayrollState>(
      listenWhen: (prev, next) =>
          prev.actionError != next.actionError && next.actionError != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(state.actionError!)),
        );
      },
      builder: (context, state) {
        final cubit = context.read<MyPayrollCubit>();
        final data = state.data;
        final tabs = <String>[
          'Payslips',
          'Salary Structure',
          'Leave Balances',
          'Increments',
          'Documents',
          if (data != null && (data.structures.isNotEmpty || data.advances.isNotEmpty))
            'My Advances',
        ];
        final activeTab = tabs.contains(_tab) ? _tab : 'Payslips';

        return Scaffold(
          appBar: AppBar(
            title: const Text('My Payroll'),
            actions: [
              IconButton(
                tooltip: 'Refresh payroll',
                icon: const Icon(Icons.refresh),
                onPressed: state.loading ? null : () => cubit.load(),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => cubit.load(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 12, 16, 28 + bottomInset),
              children: [
                if (state.busy) const LinearProgressIndicator(),
                _MonthBar(
                  period: state.period,
                  onPrev: () => cubit.load(_shiftMonth(state.period, -1)),
                  onNext: () => cubit.load(_shiftMonth(state.period, 1)),
                ),
                const SizedBox(height: 12),
                if (state.loading && data == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.error != null && data == null)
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
                            onPressed: () => cubit.load(),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (data != null) ...[
                  _PayrollStatsGrid(data: data),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final label in tabs) ...[
                          ChoiceChip(
                            label: Text(label),
                            selected: activeTab == label,
                            onSelected: (_) => setState(() => _tab = label),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  switch (activeTab) {
                    'Payslips' => _PayslipsSection(
                        slips: data.slips,
                        onTap: (slip) => _openSlipDetails(context, data, slip),
                      ),
                    'Salary Structure' => _StructureSection(structures: data.structures),
                    'Leave Balances' => _LeaveBalancesSection(balances: data.balances),
                    'Increments' => _AdjustmentsSection(
                        items: data.increments,
                        emptyTitle: 'No increments yet',
                        emptySubtitle: 'Applied salary increments will appear here.',
                      ),
                    'Documents' => _DocumentsSection(
                        documents: data.documents,
                        onInspect: (doc) async {
                          final msg = await cubit.inspectDocument(doc.id);
                          if (msg != null && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                          }
                        },
                      ),
                    'My Advances' => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            onPressed: state.busy
                                ? null
                                : () => _openAdvanceSheet(context, state.period),
                            icon: const Icon(Icons.add),
                            label: const Text('Request Salary Advance'),
                          ),
                          const SizedBox(height: 12),
                          _AdjustmentsSection(
                            items: data.advances,
                            emptyTitle: 'No salary advances',
                            emptySubtitle: 'Your advance requests and repayment status appear here.',
                          ),
                        ],
                      ),
                    _ => const SizedBox.shrink(),
                  },
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.period,
    required this.onPrev,
    required this.onNext,
  });

  final String period;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    period,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    'Personal payroll statement',
                    style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}

class _PayrollStatsGrid extends StatelessWidget {
  const _PayrollStatsGrid({required this.data});

  final MyPayrollData data;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final leaveLabel = data.totalRemainingLeave == data.totalRemainingLeave.roundToDouble()
        ? '${data.totalRemainingLeave.toInt()} days'
        : '${data.totalRemainingLeave.toStringAsFixed(1)} days';

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Latest Net',
                value: _inr(data.latestNet),
                bg: colors.primaryContainer,
                fg: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'Earned this FY',
                value: _inr(data.earnedThisFy),
                bg: colors.secondaryContainer,
                fg: colors.onSecondaryContainer,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Leave Balance',
                value: leaveLabel,
                bg: colors.tertiaryContainer,
                fg: colors.onTertiaryContainer,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'Increments',
                value: '${data.increments.length}',
                bg: Color.lerp(colors.primaryContainer, colors.secondaryContainer, 0.5)!,
                fg: colors.onSurface,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.bg,
    required this.fg,
  });

  final String label;
  final String value;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.labelSmall?.copyWith(color: fg.withValues(alpha: 0.85))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: text.titleLarge?.copyWith(color: fg, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _PayslipsSection extends StatelessWidget {
  const _PayslipsSection({required this.slips, required this.onTap});

  final List<PayslipRecord> slips;
  final void Function(PayslipRecord) onTap;

  @override
  Widget build(BuildContext context) {
    if (slips.isEmpty) {
      return const _EmptySectionCard(
        icon: Icons.receipt_long_outlined,
        title: 'No payslips yet',
        subtitle: 'Your published salary slips will appear here.',
      );
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        for (final slip in slips) ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onTap(slip),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            slip.period,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Chip(
                          label: Text(
                            slip.status,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
                          ),
                          visualDensity: VisualDensity.compact,
                          side: BorderSide.none,
                          backgroundColor: const Color(0xFFDDF1E4),
                          labelStyle: const TextStyle(color: Color(0xFF1D6242)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _MiniMetric('Gross', _inr(slip.gross))),
                        Expanded(child: _MiniMetric('Deductions', _inr(slip.deductions))),
                        Expanded(
                          child: _MiniMetric(
                            'Net Pay',
                            _inr(slip.net),
                            highlight: colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _StructureSection extends StatelessWidget {
  const _StructureSection({required this.structures});

  final List<SalaryStructureRecord> structures;

  @override
  Widget build(BuildContext context) {
    if (structures.isEmpty) {
      return const _EmptySectionCard(
        icon: Icons.account_balance_wallet_outlined,
        title: 'No salary structure assigned',
        subtitle: 'Once HR configures your salary structure, it will show here.',
      );
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        for (final row in structures) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Effective from ${row.effective} · ${row.wageBasis}',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _MiniMetric('Gross', _inr(row.previewGross))),
                      Expanded(child: _MiniMetric('Deductions', _inr(row.previewDeductions))),
                      Expanded(
                        child: _MiniMetric('Net', _inr(row.previewNet), highlight: colors.primary),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Text(
                    'Basic: ${_inr(row.basic)}'
                    '${row.maskedAccount.isNotEmpty ? ' · ${row.bank} ${row.maskedAccount}' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  if (row.items.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final item in row.items)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              item.calculation == 'FORMULA'
                                  ? '${item.name} · ${item.formula}'
                                  : item.calculation == 'FIXED'
                                      ? '${item.name} · ${_inr(item.value)}'
                                      : '${item.name} · ${item.value}%',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

String _fmtDays(double value) =>
    value == value.roundToDouble() ? '${value.toInt()}' : value.toStringAsFixed(1);

class _LeaveBalancesSection extends StatelessWidget {
  const _LeaveBalancesSection({required this.balances});

  final List<PayrollLeaveBalance> balances;

  @override
  Widget build(BuildContext context) {
    if (balances.isEmpty) {
      return const _EmptySectionCard(
        icon: Icons.balance_outlined,
        title: 'No leave balances',
        subtitle: 'Your leave quota summary will appear here.',
      );
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        for (final b in balances) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          b.name,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '${_fmtDays(b.remainingDays)} left',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _MiniMetric('Quota', _fmtDays(b.annualLimit))),
                      Expanded(child: _MiniMetric('Used', _fmtDays(b.usedDays))),
                      Expanded(child: _MiniMetric('Pending', _fmtDays(b.pendingDays))),
                      Expanded(child: _MiniMetric('Encashed', _fmtDays(b.encashedDays))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _AdjustmentsSection extends StatelessWidget {
  const _AdjustmentsSection({
    required this.items,
    required this.emptyTitle,
    required this.emptySubtitle,
  });

  final List<PayrollAdjustmentRecord> items;
  final String emptyTitle;
  final String emptySubtitle;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return _EmptySectionCard(
        icon: Icons.trending_up_outlined,
        title: emptyTitle,
        subtitle: emptySubtitle,
      );
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        for (final item in items) ...[
          Card(
            child: ListTile(
              title: Text(
                '${item.period} · ${_inr(item.amount)}',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                item.isLoan
                    ? '${item.reason}\nInstallment: ${_inr(item.installment)}'
                    : item.reason,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
              trailing: Chip(
                visualDensity: VisualDensity.compact,
                side: BorderSide.none,
                label: Text(item.status, style: const TextStyle(fontSize: 11)),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _DocumentsSection extends StatelessWidget {
  const _DocumentsSection({required this.documents, required this.onInspect});

  final List<PayrollDocumentRecord> documents;
  final void Function(PayrollDocumentRecord) onInspect;

  @override
  Widget build(BuildContext context) {
    if (documents.isEmpty) {
      return const _EmptySectionCard(
        icon: Icons.picture_as_pdf_outlined,
        title: 'No payroll documents',
        subtitle: 'Personal salary certificates and PDFs will appear here.',
      );
    }
    return Column(
      children: [
        for (final doc in documents) ...[
          Card(
            child: ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text(doc.name),
              subtitle: doc.createdAt.isNotEmpty ? Text(doc.createdAt) : null,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onInspect(doc),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _PayslipDetailSheet extends StatelessWidget {
  const _PayslipDetailSheet({required this.school, required this.slip});

  final String school;
  final PayslipRecord slip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final b = slip.breakdown;

    Widget lineSection(String title, List<PayrollLineItem> lines) {
      if (lines.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text(line.name)),
                    Text(_inr(line.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(school, style: theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
            Text(
              'Payslip · ${slip.period}',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${b.displayPayable} of ${b.displayDivisor} payable days · ${slip.status}',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
            const Divider(height: 24),
            lineSection('Earnings', b.earnings),
            lineSection('Deductions', b.deductions),
            lineSection('Employer Costs (excluded from net)', b.employer),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Net Pay', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                Text(
                  _inr(slip.net),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AdvanceRequestSheet extends StatefulWidget {
  const _AdvanceRequestSheet({required this.defaultPeriod});

  final String defaultPeriod;

  @override
  State<_AdvanceRequestSheet> createState() => _AdvanceRequestSheetState();
}

class _AdvanceRequestSheetState extends State<_AdvanceRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _periodCtrl;
  final _amountCtrl = TextEditingController();
  final _installmentCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _periodCtrl = TextEditingController(text: widget.defaultPeriod);
  }

  @override
  void dispose() {
    _periodCtrl.dispose();
    _amountCtrl.dispose();
    _installmentCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final installment = double.tryParse(_installmentCtrl.text.trim()) ?? 0;
    setState(() => _submitting = true);
    final ok = await context.read<MyPayrollCubit>().requestAdvance(
          period: _periodCtrl.text.trim(),
          amount: amount,
          installment: installment,
          reason: _reasonCtrl.text,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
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
                  'Request Salary Advance',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _periodCtrl,
                  decoration: const InputDecoration(
                    labelText: 'First Deduction Month (YYYY-MM) *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      RegExp(r'^20\d\d-(0[1-9]|1[0-2])$').hasMatch((v ?? '').trim())
                          ? null
                          : 'Use YYYY-MM format',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Requested Amount (₹) *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    return n == null || n <= 0 ? 'Enter a valid amount' : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _installmentCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Monthly Installment (₹) *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    final inst = double.tryParse((v ?? '').trim());
                    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
                    if (inst == null || inst <= 0) return 'Enter a valid installment';
                    if (amt > 0 && inst > amt) return 'Cannot exceed requested amount';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _reasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Reason *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Reason is required' : null,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Submit for Review'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric(this.label, this.value, {this.highlight});

  final String label;
  final String value;
  final Color? highlight;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
        Text(
          value,
          style: text.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: highlight,
          ),
        ),
      ],
    );
  }
}

class _EmptySectionCard extends StatelessWidget {
  const _EmptySectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 38, color: colors.onSurfaceVariant),
            const SizedBox(height: 10),
            Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
