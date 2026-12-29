import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/widgets/swipe_up_back_bar.dart';
import 'package:school_erp_app/features/standards/data/standard_models.dart';
import 'package:school_erp_app/features/standards/repository/standards_repository.dart';

class StandardsPage extends StatefulWidget {
  const StandardsPage({super.key});

  @override
  State<StandardsPage> createState() => _StandardsPageState();
}

class _StandardsPageState extends State<StandardsPage> {
  final _searchCtrl = TextEditingController();

  bool _loading = true;
  String _error = '';
  StandardsSummary _summary = const StandardsSummary();
  List<StandardDomainGroup> _domains = const [];
  final Map<String, List<CompetencyStandardItem>> _recordsByDomain = {};
  final Set<String> _loadingDomains = {};

  String _subjectId = '';
  String _source = '';
  String _status = '';
  int _reloadSeq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<StandardsRepository>();
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final results = await Future.wait<Object?>([
        repo.fetchSummary(session),
        repo.fetchDomains(
          session,
          subjectId: _subjectId,
          search: _searchCtrl.text,
          source: _source,
          status: _status,
          limit: 50,
        ),
      ]);
      if (!mounted) return;
      final domainResult =
          results[1] as ({List<StandardDomainGroup> domains, Map<String, Object?> meta});
      setState(() {
        _summary = results[0] as StandardsSummary;
        _domains = domainResult.domains;
        _recordsByDomain.clear();
        _reloadSeq += 1;
        _loading = false;
      });
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load competency standards.';
        _loading = false;
      });
    }
  }

  Future<void> _loadDomainRecords(StandardDomainGroup group) async {
    final key = '${group.subjectId}:${group.domainKey}';
    if (_loadingDomains.contains(key)) return;
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<StandardsRepository>();
    setState(() => _loadingDomains.add(key));
    try {
      final items = await repo.fetchStandards(
        session,
        subjectId: group.subjectId,
        domainKey: group.domainKey,
        search: _searchCtrl.text,
        source: _source,
        status: _status,
      );
      if (!mounted) return;
      setState(() {
        _recordsByDomain[key] = items;
        _loadingDomains.remove(key);
      });
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _loadingDomains.remove(key));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDomains.remove(key));
    }
  }

  Future<void> _openForm({CompetencyStandardItem? existing}) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<StandardsRepository>();
    final activeSubjects = _summary.subjects
        .where((s) => s.isActive || s.id == existing?.subjectId)
        .toList();
    if (activeSubjects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create an active Subject in Master before adding standards.')),
      );
      return;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _StandardFormSheet(
        session: session,
        repo: repo,
        subjects: activeSubjects,
        defaultSubjectId: _subjectId,
        existing: existing,
      ),
    );
    if (saved == true && mounted) {
      await _load();
    }
  }

  Future<void> _deleteStandard(CompetencyStandardItem item) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<StandardsRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete standard?'),
        content: Text('Remove "${item.code} — ${item.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await repo.deleteStandard(session, item.id, item.revision);
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Standard deleted.')));
      await _load();
    } on ApiException catch (err) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(err.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.select((AuthSessionCubit c) => c.state.profile);
    final canCreate = profile?.hasPermission('standards:create') ?? false;
    final canEdit = profile?.hasPermission('standards:update') ?? false;
    final canDelete = profile?.hasPermission('standards:delete') ?? false;
    final subjectMap = {for (final s in _summary.subjects) s.id: s};
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Competency Standards'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: _loading ? null : () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Add Standard'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
          children: [
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'Total',
                    value: '${_summary.total}',
                    icon: Icons.fact_check_outlined,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricTile(
                    label: 'Subjects',
                    value: '${_summary.subjectsCovered}',
                    icon: Icons.menu_book_outlined,
                    color: Colors.indigo,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricTile(
                    label: 'Custom',
                    value: '${_summary.custom}',
                    icon: Icons.edit_note_outlined,
                    color: Colors.teal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search code, title, description or domain',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchCtrl.clear();
                          _load();
                        },
                        icon: const Icon(Icons.clear),
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _load(),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _subjectId.isEmpty ? null : _subjectId,
                      hint: const Text('All Subjects'),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('All Subjects')),
                        for (final s in _summary.subjects)
                          DropdownMenuItem(value: s.id, child: Text(s.name)),
                      ],
                      onChanged: (value) {
                        setState(() => _subjectId = value ?? '');
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  ChoiceChip(
                    label: const Text('All Sources'),
                    selected: _source.isEmpty,
                    onSelected: (_) {
                      setState(() => _source = '');
                      _load();
                    },
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Framework'),
                    selected: _source == 'FRAMEWORK',
                    onSelected: (_) {
                      setState(() => _source = 'FRAMEWORK');
                      _load();
                    },
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Custom'),
                    selected: _source == 'CUSTOM',
                    onSelected: (_) {
                      setState(() => _source = 'CUSTOM');
                      _load();
                    },
                  ),
                  const SizedBox(width: 12),
                  ChoiceChip(
                    label: const Text('Active Only'),
                    selected: _status == 'ACTIVE',
                    onSelected: (selected) {
                      setState(() => _status = selected ? 'ACTIVE' : '');
                      _load();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error.isNotEmpty)
              _ErrorCard(message: _error, onRetry: _load)
            else if (_domains.isEmpty)
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.fact_check_outlined, size: 36, color: colors.outline),
                      const SizedBox(height: 8),
                      Text('No competency standards found', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        'Try adjusting filters or add a new learning outcome.',
                        style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final group in _domains)
                _DomainAccordionCard(
                  key: ValueKey('$_reloadSeq:${group.subjectId}:${group.domainKey}'),
                  group: group,
                  subject: subjectMap[group.subjectId],
                  records: _recordsByDomain['${group.subjectId}:${group.domainKey}'],
                  loading: _loadingDomains.contains('${group.subjectId}:${group.domainKey}'),
                  canEdit: canEdit,
                  canDelete: canDelete,
                  onExpand: () => _loadDomainRecords(group),
                  onEdit: (item) => _openForm(existing: item),
                  onDelete: _deleteStandard,
                ),
          ],
        ),
      ),
      bottomNavigationBar: SwipeUpBackBar(onBack: () => Navigator.of(context).maybePop()),
    );
  }
}

class _DomainAccordionCard extends StatelessWidget {
  const _DomainAccordionCard({
    super.key,
    required this.group,
    required this.subject,
    required this.records,
    required this.loading,
    required this.canEdit,
    required this.canDelete,
    required this.onExpand,
    required this.onEdit,
    required this.onDelete,
  });

  final StandardDomainGroup group;
  final StandardSubjectOption? subject;
  final List<CompetencyStandardItem>? records;
  final bool loading;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback onExpand;
  final ValueChanged<CompetencyStandardItem> onEdit;
  final ValueChanged<CompetencyStandardItem> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: ExpansionTile(
        shape: const Border(),
        onExpansionChanged: (expanded) {
          if (expanded && records == null) {
            onExpand();
          }
        },
        title: Text(group.domain, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(
          '${subject?.name ?? 'Subject'} · ${group.count} ${group.count == 1 ? 'standard' : 'standards'}',
          style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        children: [
          if (loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (records == null || records!.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No standards in this domain.'),
            )
          else
            for (final item in records!) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _TagPill(text: item.code, color: colors.primary),
                        _TagPill(
                          text: item.isActive ? 'Active' : 'Archived',
                          color: item.isActive ? Colors.green.shade700 : colors.outline,
                        ),
                        _TagPill(
                          text: item.framework.isNotEmpty ? item.framework : 'Custom',
                          color: item.framework.isNotEmpty ? Colors.indigo : colors.secondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(item.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(item.description, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                    if (canEdit || canDelete) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (canEdit)
                            TextButton.icon(
                              onPressed: () => onEdit(item),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Edit'),
                            ),
                          if (canDelete)
                            TextButton.icon(
                              onPressed: () => onDelete(item),
                              style: TextButton.styleFrom(foregroundColor: colors.error),
                              icon: const Icon(Icons.delete_outline, size: 16),
                              label: const Text('Delete'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _StandardFormSheet extends StatefulWidget {
  const _StandardFormSheet({
    required this.session,
    required this.repo,
    required this.subjects,
    required this.defaultSubjectId,
    this.existing,
  });

  final Session session;
  final StandardsRepository repo;
  final List<StandardSubjectOption> subjects;
  final String defaultSubjectId;
  final CompetencyStandardItem? existing;

  @override
  State<_StandardFormSheet> createState() => _StandardFormSheetState();
}

class _StandardFormSheetState extends State<_StandardFormSheet> {
  late String _subjectId;
  late final TextEditingController _domainCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _frameworkCtrl;
  late bool _isActive;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _subjectId = ex?.subjectId ??
        (widget.subjects.any((s) => s.id == widget.defaultSubjectId)
            ? widget.defaultSubjectId
            : widget.subjects.first.id);
    _domainCtrl = TextEditingController(text: ex?.domain ?? '');
    _codeCtrl = TextEditingController(text: ex?.code ?? '');
    _titleCtrl = TextEditingController(text: ex?.title ?? '');
    _descCtrl = TextEditingController(text: ex?.description ?? '');
    _frameworkCtrl = TextEditingController(text: ex?.framework ?? '');
    _isActive = ex?.isActive ?? true;
  }

  @override
  void dispose() {
    _domainCtrl.dispose();
    _codeCtrl.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _frameworkCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final domain = _domainCtrl.text.trim();
    final code = _codeCtrl.text.trim().toUpperCase();
    final title = _titleCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    if (_subjectId.isEmpty || domain.isEmpty || code.isEmpty || title.isEmpty || desc.isEmpty) {
      setState(() => _error = 'Subject, domain, code, title and learning outcome are required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      if (widget.existing != null) {
        await widget.repo.updateStandard(
          widget.session,
          id: widget.existing!.id,
          revision: widget.existing!.revision,
          subjectId: _subjectId,
          domain: domain,
          code: code,
          title: title,
          description: desc,
          framework: _frameworkCtrl.text,
          isActive: _isActive,
        );
      } else {
        await widget.repo.createStandard(
          widget.session,
          subjectId: _subjectId,
          domain: domain,
          code: code,
          title: title,
          description: desc,
          framework: _frameworkCtrl.text,
          isActive: _isActive,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Unable to save standard.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, bottomInset + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'Add Competency Standard' : 'Edit Standard',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _subjectId,
              decoration: const InputDecoration(labelText: 'Subject *', border: OutlineInputBorder()),
              items: [
                for (final s in widget.subjects)
                  DropdownMenuItem(value: s.id, child: Text(s.name)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _subjectId = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _domainCtrl,
              decoration: const InputDecoration(
                labelText: 'Domain *',
                hintText: 'e.g. Number System',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Standard Code *',
                hintText: 'e.g. MATH-NS-01',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Title *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Learning Outcome *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _frameworkCtrl,
              decoration: const InputDecoration(
                labelText: 'Curriculum Framework (optional)',
                hintText: 'e.g. NCF 2023',
                border: OutlineInputBorder(),
              ),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active Standard'),
              value: _isActive,
              onChanged: (val) => setState(() => _isActive = val),
            ),
            if (_error.isNotEmpty) ...[
              Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 8),
            ],
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving
                  ? 'Saving...'
                  : (widget.existing == null ? 'Add Standard' : 'Save Changes')),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 6),
            Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
