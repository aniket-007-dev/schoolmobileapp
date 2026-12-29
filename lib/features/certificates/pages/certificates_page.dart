import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/widgets/swipe_up_back_bar.dart';
import 'package:school_erp_app/features/certificates/data/certificate_models.dart';
import 'package:school_erp_app/features/certificates/repository/certificates_repository.dart';

class CertificatesPage extends StatefulWidget {
  const CertificatesPage({super.key});

  @override
  State<CertificatesPage> createState() => _CertificatesPageState();
}

class _CertificatesPageState extends State<CertificatesPage> {
  final _searchCtrl = TextEditingController();

  bool _loading = true;
  bool _busyAction = false;
  String _error = '';

  CertificateOptionsData _options = const CertificateOptionsData();
  List<CertificateItem> _rows = const [];
  List<CertificateRequestItem> _requests = const [];
  CertificateSummary _summary = const CertificateSummary();

  String _tab = 'ALL';
  String _typeFilter = '';
  String _requestStatus = 'PENDING';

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
    final profile = context.read<AuthSessionCubit>().state.profile;
    if (session == null || profile == null) return;

    final repo = context.read<CertificatesRepository>();
    final canViewRequests = profile.hasPermission('certificates:requests');
    final isRequestsTab = canViewRequests && _tab == 'REQUESTS';

    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final optionsFuture = repo.fetchOptions(session);
      final certsFuture = repo.fetchCertificates(
        session,
        search: _searchCtrl.text,
        type: _typeFilter,
        status: isRequestsTab || _tab == 'ALL' ? null : _tab,
      );
      final requestsFuture = isRequestsTab
          ? repo.fetchRequests(
              session,
              search: _searchCtrl.text,
              type: _typeFilter,
              status: _requestStatus,
            )
          : Future.value(const <CertificateRequestItem>[]);

      final results = await Future.wait<Object?>([optionsFuture, certsFuture, requestsFuture]);
      if (!mounted) return;
      final certRes =
          results[1] as ({List<CertificateItem> rows, CertificateSummary summary});
      setState(() {
        _options = results[0] as CertificateOptionsData;
        _rows = certRes.rows;
        _summary = certRes.summary;
        _requests = results[2] as List<CertificateRequestItem>;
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
        _error = 'Unable to load certificates.';
        _loading = false;
      });
    }
  }

  Future<void> _previewDocument(CertificateItem item) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null || _busyAction) return;
    final repo = context.read<CertificatesRepository>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyAction = true);
    try {
      final doc = await repo.fetchDocument(session, item.id);
      if (!mounted) return;
      setState(() => _busyAction = false);
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _CertificatePreviewSheet(doc: doc),
      );
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _busyAction = false);
      messenger.showSnackBar(SnackBar(content: Text(err.message)));
    }
  }

  Future<void> _runMutation(
    String title,
    String message,
    String confirmLabel,
    String successMessage,
    Future<void> Function() action, {
    bool danger = false,
  }) async {
    if (_busyAction) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: danger
                ? FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error)
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyAction = true);
    try {
      await action();
      if (!mounted) return;
      setState(() => _busyAction = false);
      messenger.showSnackBar(SnackBar(content: Text(successMessage)));
      await _load();
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _busyAction = false);
      messenger.showSnackBar(SnackBar(content: Text(err.message)));
    }
  }

  Future<void> _editDraft(CertificateItem item) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null || _busyAction) return;
    final repo = context.read<CertificatesRepository>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyAction = true);
    CertificateDocumentData doc;
    try {
      doc = await repo.fetchDocument(session, item.id);
    } on ApiException catch (err) {
      if (mounted) {
        setState(() => _busyAction = false);
        messenger.showSnackBar(SnackBar(content: Text(err.message)));
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busyAction = false);

    final titleCtrl = TextEditingController(text: doc.customTitle);
    final bodyCtrl = TextEditingController(text: doc.templateBody);
    String errText = '';
    bool saving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(ctx).bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Edit Draft (${item.serial})',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Custom Title (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bodyCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Certificate Body (HTML & {{tokens}})',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (errText.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(errText, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (bodyCtrl.text.trim().isEmpty) {
                            setModalState(() => errText = 'Template body is required.');
                            return;
                          }
                          setModalState(() {
                            saving = true;
                            errText = '';
                          });
                          try {
                            await repo.editDraft(
                              session,
                              item.id,
                              templateBody: bodyCtrl.text.trim(),
                              customTitle: titleCtrl.text,
                              revision: doc.revision,
                            );
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } on ApiException catch (err) {
                            if (ctx.mounted) {
                              setModalState(() {
                                saving = false;
                                errText = err.message;
                              });
                            }
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save Draft'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    titleCtrl.dispose();
    bodyCtrl.dispose();
    if (saved == true && mounted) {
      await _load();
    }
  }

  Future<void> _openGenerateSheet() async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<CertificatesRepository>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _GenerateCertificateSheet(
        session: session,
        repo: repo,
        options: _options,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Certificate draft generated.')),
      );
      await _load();
    }
  }

  Future<void> _approveRequest(CertificateRequestItem req) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null || _busyAction) return;
    final repo = context.read<CertificatesRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final purposeCtrl = TextEditingController(text: req.purpose);
    final defaultDate = _options.today.isNotEmpty
        ? _options.today
        : DateTime.now().toIso8601String().substring(0, 10);
    final dateCtrl = TextEditingController(text: defaultDate);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve Request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Generate draft certificate for ${req.studentName}?'),
            const SizedBox(height: 10),
            TextField(
              controller: dateCtrl,
              decoration: const InputDecoration(
                labelText: 'Certificate Date (YYYY-MM-DD)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: purposeCtrl,
              decoration: const InputDecoration(
                labelText: 'Purpose / Note',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Approve')),
        ],
      ),
    );
    if (ok == true) {
      setState(() => _busyAction = true);
      try {
        await repo.approveRequest(
          session,
          req.id,
          documentDate: dateCtrl.text.trim(),
          purpose: purposeCtrl.text,
        );
        if (mounted) {
          setState(() => _busyAction = false);
          messenger.showSnackBar(const SnackBar(content: Text('Request approved & draft created.')));
          await _load();
        }
      } on ApiException catch (err) {
        if (mounted) {
          setState(() => _busyAction = false);
          messenger.showSnackBar(SnackBar(content: Text(err.message)));
        }
      }
    }
    purposeCtrl.dispose();
    dateCtrl.dispose();
  }

  Future<void> _rejectRequest(CertificateRequestItem req) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null || _busyAction) return;
    final repo = context.read<CertificatesRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Request'),
        content: TextField(
          controller: noteCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Rejection Reason *',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reject')),
        ],
      ),
    );
    if (ok == true && noteCtrl.text.trim().isNotEmpty) {
      setState(() => _busyAction = true);
      try {
        await repo.rejectRequest(session, req.id, noteCtrl.text);
        if (mounted) {
          setState(() => _busyAction = false);
          messenger.showSnackBar(const SnackBar(content: Text('Request rejected.')));
          await _load();
        }
      } on ApiException catch (err) {
        if (mounted) {
          setState(() => _busyAction = false);
          messenger.showSnackBar(SnackBar(content: Text(err.message)));
        }
      }
    }
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.select((AuthSessionCubit c) => c.state.session);
    final profile = context.select((AuthSessionCubit c) => c.state.profile);
    final canCreate = profile?.hasPermission('certificates:create') ?? false;
    final canIssue = profile?.hasPermission('certificates:issue') ?? false;
    final canSend = profile?.hasPermission('certificates:send') ?? false;
    final canDelete = profile?.hasPermission('certificates:delete') ?? false;
    final canRequests = profile?.hasPermission('certificates:requests') ?? false;
    final canSign = profile?.hasPermission('certificates:sign') ?? false;
    final canAttendance = profile?.hasPermission('attendance:read') ?? false;
    final isRequests = canRequests && _tab == 'REQUESTS';

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Certificates'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: canCreate && _options.types.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _loading ? null : _openGenerateSheet,
              icon: const Icon(Icons.add),
              label: const Text('Generate'),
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
                Expanded(child: _StatCard(label: 'Total', value: '${_summary.total}')),
                const SizedBox(width: 8),
                Expanded(child: _StatCard(label: 'Drafts', value: '${_summary.draft}')),
                const SizedBox(width: 8),
                Expanded(child: _StatCard(label: 'Issued', value: '${_summary.issued}')),
                const SizedBox(width: 8),
                Expanded(child: _StatCard(label: 'Month', value: '${_summary.thisMonth}')),
              ],
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in [
                    ('ALL', 'All (${_summary.total})'),
                    ('DRAFT', 'Draft (${_summary.draft})'),
                    ('ISSUED', 'Issued (${_summary.issued})'),
                    if (canRequests) ('REQUESTS', 'Requests (${_summary.pendingRequests})'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(entry.$2),
                      selected: _tab == entry.$1,
                      onSelected: (_) {
                        setState(() => _tab = entry.$1);
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: isRequests ? 'Search student or purpose' : 'Search name or serial',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _load(),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _typeFilter.isEmpty ? null : _typeFilter,
                    hint: const Text('Type'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('All Types')),
                      for (final t in _options.types)
                        DropdownMenuItem(value: t.value, child: Text(t.label)),
                    ],
                    onChanged: (v) {
                      setState(() => _typeFilter = v ?? '');
                      _load();
                    },
                  ),
                ),
              ],
            ),
            if (isRequests) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final st in ['PENDING', 'APPROVED', 'REJECTED'])
                    ChoiceChip(
                      label: Text(st),
                      selected: _requestStatus == st,
                      onSelected: (_) {
                        setState(() => _requestStatus = st);
                        _load();
                      },
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error.isNotEmpty)
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(_error, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      OutlinedButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                ),
              )
            else if (isRequests)
              if (_requests.isEmpty)
                const _EmptyMessage('No certificate requests match the selected filters.')
              else
                for (final req in _requests)
                  Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  req.studentName,
                                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              _StatusChip(status: req.status),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [req.type, req.classLabel, req.verifiedAt].where((s) => s.isNotEmpty).join(' · '),
                            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          if (req.purpose.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(req.purpose, style: theme.textTheme.bodyMedium),
                          ],
                          if (req.reviewNote.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text('Note: ${req.reviewNote}', style: theme.textTheme.bodySmall),
                          ],
                          if (req.isPending) ...[
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () => _rejectRequest(req),
                                  style: TextButton.styleFrom(foregroundColor: colors.error),
                                  child: const Text('Reject'),
                                ),
                                if (canCreate && (req.type != 'ATTENDANCE' || canAttendance))
                                  FilledButton(
                                    onPressed: () => _approveRequest(req),
                                    child: const Text('Approve'),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
            else if (_rows.isEmpty)
              const _EmptyMessage('No certificates found.')
            else
              for (final item in _rows)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.recipientName.isNotEmpty ? item.recipientName : item.title,
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            _StatusChip(status: item.status),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [item.title, item.recipientType, item.classLabel, item.documentDate]
                              .where((s) => s.isNotEmpty)
                              .join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        if (item.serial.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            item.serial,
                            style: theme.textTheme.labelSmall?.copyWith(color: colors.primary),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _busyAction ? null : () => _previewDocument(item),
                              icon: const Icon(Icons.visibility_outlined, size: 16),
                              label: const Text('Preview'),
                            ),
                            if (item.isDraft && canCreate && (!item.hasSignature || canSign))
                              OutlinedButton.icon(
                                onPressed: _busyAction ? null : () => _editDraft(item),
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                label: const Text('Edit'),
                              ),
                            if (item.isDraft && canIssue && session != null)
                              FilledButton.icon(
                                onPressed: _busyAction
                                    ? null
                                    : () => _runMutation(
                                          'Issue Certificate?',
                                          'Mark ${item.serial} as officially issued?',
                                          'Issue',
                                          'Certificate issued.',
                                          () => context
                                              .read<CertificatesRepository>()
                                              .issueCertificate(session, item.id),
                                        ),
                                icon: const Icon(Icons.verified_outlined, size: 16),
                                label: const Text('Issue'),
                              ),
                            if (item.isIssued &&
                                canSend &&
                                !item.isEmailed &&
                                item.canEmail &&
                                session != null)
                              OutlinedButton.icon(
                                onPressed: _busyAction
                                    ? null
                                    : () => _runMutation(
                                          'Email Certificate?',
                                          'Send ${item.serial} to recipient / guardian?',
                                          'Send Email',
                                          'Certificate emailed.',
                                          () => context
                                              .read<CertificatesRepository>()
                                              .sendCertificate(session, item.id),
                                        ),
                                icon: const Icon(Icons.send_outlined, size: 16),
                                label: const Text('Email'),
                              ),
                            if (item.isIssued &&
                                canCreate &&
                                (!item.hasSignature || canSign) &&
                                (item.type != 'ATTENDANCE' || canAttendance) &&
                                session != null)
                              OutlinedButton.icon(
                                onPressed: _busyAction
                                    ? null
                                    : () => _runMutation(
                                          'Duplicate Draft?',
                                          'Create a duplicate draft from ${item.serial}?',
                                          'Duplicate',
                                          'Duplicate draft created.',
                                          () => context
                                              .read<CertificatesRepository>()
                                              .duplicateCertificate(session, item.id),
                                        ),
                                icon: const Icon(Icons.copy_outlined, size: 16),
                                label: const Text('Duplicate'),
                              ),
                            if (canDelete && session != null)
                              TextButton.icon(
                                onPressed: _busyAction
                                    ? null
                                    : () => _runMutation(
                                          'Remove Certificate?',
                                          'Delete ${item.serial} from the certificate register?',
                                          'Delete',
                                          'Certificate deleted.',
                                          () => context
                                              .read<CertificatesRepository>()
                                              .deleteCertificate(session, item.id),
                                          danger: true,
                                        ),
                                style: TextButton.styleFrom(foregroundColor: colors.error),
                                icon: const Icon(Icons.delete_outline, size: 16),
                                label: const Text('Delete'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
      bottomNavigationBar: SwipeUpBackBar(onBack: () => Navigator.of(context).maybePop()),
    );
  }
}

class _CertificatePreviewSheet extends StatelessWidget {
  const _CertificatePreviewSheet({required this.doc});

  final CertificateDocumentData doc;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final paragraphs = _stripHtmlToParagraphs(doc.html);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.94,
      builder: (_, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.primary, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  doc.schoolName.toUpperCase(),
                  style: theme.textTheme.labelMedium?.copyWith(
                    letterSpacing: 1.2,
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  doc.title,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    _StatusChip(status: doc.draft ? 'DRAFT' : 'ISSUED'),
                    Chip(label: Text(doc.documentDate), visualDensity: VisualDensity.compact),
                  ],
                ),
                const Divider(height: 24),
                for (final block in paragraphs) ...[
                  Text(
                    block,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    textAlign: TextAlign.left,
                  ),
                  const SizedBox(height: 10),
                ],
                if (doc.signatoryName.isNotEmpty || doc.signatoryTitle.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (doc.signatoryName.isNotEmpty)
                          Text(
                            doc.signatoryName,
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        if (doc.signatoryTitle.isNotEmpty)
                          Text(doc.signatoryTitle, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
                const Divider(height: 24),
                Text(
                  'Serial: ${doc.serial}',
                  style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static List<String> _stripHtmlToParagraphs(String html) {
    final normalized = html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|h2|h3|tr|li|div)>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'</(th|td)>', caseSensitive: false), ': ')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
    return normalized
        .split(RegExp(r'\n{2,}'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
}

class _GenerateCertificateSheet extends StatefulWidget {
  const _GenerateCertificateSheet({
    required this.session,
    required this.repo,
    required this.options,
  });

  final Session session;
  final CertificatesRepository repo;
  final CertificateOptionsData options;

  @override
  State<_GenerateCertificateSheet> createState() => _GenerateCertificateSheetState();
}

class _GenerateCertificateSheetState extends State<_GenerateCertificateSheet> {
  late String _type;
  late String _recipientType;
  late final TextEditingController _dateCtrl;
  final _searchCtrl = TextEditingController();
  final _purposeCtrl = TextEditingController();
  final _manualNameCtrl = TextEditingController();
  final _manualEmailCtrl = TextEditingController();
  final _customTitleCtrl = TextEditingController();
  final _attFromCtrl = TextEditingController();
  final _attToCtrl = TextEditingController();

  List<CertificateRecipientItem> _recipients = const [];
  final Set<String> _selectedIds = {};
  String _locationId = '';
  bool _searching = false;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _type = widget.options.types.first.value;
    final allowed = _allowedRecipients();
    _recipientType = allowed.isNotEmpty ? allowed.first : 'STUDENT';
    final today = widget.options.today.isNotEmpty
        ? widget.options.today
        : DateTime.now().toIso8601String().substring(0, 10);
    _dateCtrl = TextEditingController(text: today);
    if (widget.options.locations.isNotEmpty) {
      _locationId = widget.options.locations.first.value;
    }
  }

  @override
  void dispose() {
    _dateCtrl.dispose();
    _searchCtrl.dispose();
    _purposeCtrl.dispose();
    _manualNameCtrl.dispose();
    _manualEmailCtrl.dispose();
    _customTitleCtrl.dispose();
    _attFromCtrl.dispose();
    _attToCtrl.dispose();
    super.dispose();
  }

  List<String> _allowedRecipients() {
    for (final t in widget.options.types) {
      if (t.value == _type) return t.recipients;
    }
    return const ['STUDENT'];
  }

  Future<void> _searchRecipients() async {
    if (_recipientType == 'NONE') return;
    final term = _searchCtrl.text.trim();
    if (term.length < 2) {
      setState(() => _error = 'Enter at least 2 characters to search recipients.');
      return;
    }
    setState(() {
      _searching = true;
      _error = '';
    });
    try {
      final rows = await widget.repo.fetchRecipients(
        widget.session,
        recipientType: _recipientType,
        search: term,
      );
      if (!mounted) return;
      setState(() {
        _recipients = rows;
        _searching = false;
      });
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = err.message;
      });
    }
  }

  Future<void> _submit() async {
    if (_recipientType == 'NONE' && _manualNameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter recipient name.');
      return;
    }
    if (_recipientType != 'NONE' && _selectedIds.isEmpty) {
      setState(() => _error = 'Search and select at least one recipient.');
      return;
    }
    if (_type == 'CUSTOM' && _customTitleCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter a custom certificate title.');
      return;
    }
    if (_type == 'PARTICIPATION' && _purposeCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter the activity or event.');
      return;
    }
    if (_type == 'ATTENDANCE' &&
        (_attFromCtrl.text.trim().isEmpty || _attToCtrl.text.trim().isEmpty)) {
      setState(() => _error = 'Enter attendance From and To dates (YYYY-MM-DD).');
      return;
    }

    final payload = <String, Object?>{
      'operationId': CertificatesRepository.newOperationId(),
      'type': _type,
      'recipientType': _recipientType,
      'documentDate': _dateCtrl.text.trim(),
      if (_purposeCtrl.text.trim().isNotEmpty) 'purpose': _purposeCtrl.text.trim(),
      if (_type == 'CUSTOM') 'customTitle': _customTitleCtrl.text.trim(),
      if (_type == 'ATTENDANCE')
        'attendance': {
          'from': _attFromCtrl.text.trim(),
          'to': _attToCtrl.text.trim(),
        },
      if (_recipientType == 'STUDENT') 'studentIds': _selectedIds.toList(),
      if (_recipientType != 'STUDENT' && _recipientType != 'NONE')
        'recipientIds': _selectedIds.toList(),
      if (_recipientType == 'NONE') ...{
        'recipientName': _manualNameCtrl.text.trim(),
        if (_manualEmailCtrl.text.trim().isNotEmpty)
          'recipientEmail': _manualEmailCtrl.text.trim(),
        if (_locationId.isNotEmpty) 'locationId': _locationId,
      },
    };

    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await widget.repo.generate(widget.session, payload);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = err.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed = _allowedRecipients();
    if (!allowed.contains(_recipientType) && allowed.isNotEmpty) {
      _recipientType = allowed.first;
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Generate Certificate Draft',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Certificate Type', border: OutlineInputBorder()),
              items: [
                for (final t in widget.options.types)
                  DropdownMenuItem(value: t.value, child: Text(t.label)),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _type = v;
                  final nextAllowed = _allowedRecipients();
                  if (!nextAllowed.contains(_recipientType)) {
                    _recipientType = nextAllowed.first;
                    _selectedIds.clear();
                    _recipients = const [];
                  }
                });
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _recipientType,
              decoration: const InputDecoration(labelText: 'Recipient Group', border: OutlineInputBorder()),
              items: [
                for (final r in widget.options.recipientTypes.where((e) => allowed.contains(e.value)))
                  DropdownMenuItem(value: r.value, child: Text(r.label)),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _recipientType = v;
                  _selectedIds.clear();
                  _recipients = const [];
                });
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _dateCtrl,
              decoration: const InputDecoration(
                labelText: 'Certificate Date (YYYY-MM-DD)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_type == 'CUSTOM') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _customTitleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Custom Certificate Title *',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (_type == 'ATTENDANCE') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _attFromCtrl,
                      decoration: const InputDecoration(
                        labelText: 'From (YYYY-MM-DD)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _attToCtrl,
                      decoration: const InputDecoration(
                        labelText: 'To (YYYY-MM-DD)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _purposeCtrl,
              decoration: InputDecoration(
                labelText: _type == 'PARTICIPATION' ? 'Activity / Event *' : 'Purpose / Note',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (_recipientType == 'NONE') ...[
              TextField(
                controller: _manualNameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Recipient Name *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _manualEmailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Recipient Email (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Search recipient by name / ID',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _searchRecipients(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _searching ? null : _searchRecipients,
                    child: Text(_searching ? '...' : 'Find'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final r in _recipients)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _selectedIds.contains(r.id),
                  title: Text(r.recipientName),
                  subtitle: r.subtitle.isNotEmpty ? Text(r.subtitle) : null,
                  onChanged: (checked) {
                    setState(() {
                      if (checked == true) {
                        _selectedIds.add(r.id);
                      } else {
                        _selectedIds.remove(r.id);
                      }
                    });
                  },
                ),
            ],
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Generating...' : 'Generate Draft'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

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
            Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      'ISSUED' || 'APPROVED' => (Colors.green.withValues(alpha: 0.14), Colors.green.shade800),
      'REJECTED' => (Colors.red.withValues(alpha: 0.14), Colors.red.shade800),
      _ => (Colors.orange.withValues(alpha: 0.14), Colors.orange.shade800),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        status,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
