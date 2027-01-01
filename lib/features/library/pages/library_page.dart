import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/library/data/library_models.dart';
import 'package:school_erp_app/features/library/repository/library_repository.dart';

enum _LibraryTab { scan, catalog, circulation, members, reservations }

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  _LibraryTab _tab = _LibraryTab.scan;
  bool _loading = true;
  bool _busy = false;
  String _error = '';

  LibraryOptionsData _options = const LibraryOptionsData();
  final _scanCtrl = TextEditingController();
  LibraryScanResult? _scanResult;

  final _bookSearchCtrl = TextEditingController();
  final String _bookCategory = 'ALL';
  String _bookAvailability = 'ALL';
  List<LibraryBookItem> _books = const [];

  final _loanSearchCtrl = TextEditingController();
  String _loanStatus = 'ALL';
  List<LibraryLoanItem> _loans = const [];

  final _memberSearchCtrl = TextEditingController();
  String _memberType = 'ALL';
  List<LibraryMemberItem> _members = const [];

  List<LibraryReservationItem> _reservations = const [];

  @override
  void initState() {
    super.initState();
    final profile = context.read<AuthSessionCubit>().state.profile;
    final canScan = profile?.isCentralAdmin == true ||
        (profile?.hasAnyPermission(const ['library:catalog', 'library:circulate']) ?? false);
    _tab = canScan ? _LibraryTab.scan : _LibraryTab.circulation;
    _load();
  }

  @override
  void dispose() {
    _scanCtrl.dispose();
    _bookSearchCtrl.dispose();
    _loanSearchCtrl.dispose();
    _memberSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<LibraryRepository>();
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final opts = await repo.fetchOptions(session);
      Object? tabData;
      switch (_tab) {
        case _LibraryTab.scan:
          tabData = null;
        case _LibraryTab.catalog:
          tabData = await repo.fetchBooks(
            session,
            search: _bookSearchCtrl.text,
            category: _bookCategory,
            availability: _bookAvailability,
          );
        case _LibraryTab.circulation:
          tabData = await repo.fetchLoans(
            session,
            status: _loanStatus,
            search: _loanSearchCtrl.text,
          );
        case _LibraryTab.members:
          tabData = await repo.fetchMembers(
            session,
            userType: _memberType,
            search: _memberSearchCtrl.text,
          );
        case _LibraryTab.reservations:
          tabData = await repo.fetchReservations(session);
      }
      if (!mounted) return;
      setState(() {
        _options = opts;
        if (tabData is List<LibraryBookItem>) _books = tabData;
        if (tabData is List<LibraryLoanItem>) _loans = tabData;
        if (tabData is List<LibraryMemberItem>) _members = tabData;
        if (tabData is List<LibraryReservationItem>) _reservations = tabData;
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
        _error = 'Unable to load library workspace.';
        _loading = false;
      });
    }
  }

  Future<void> _runScan() async {
    final code = _scanCtrl.text.trim();
    if (code.isEmpty || _busy) return;
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<LibraryRepository>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final result = await repo.scanLookup(session, code);
      if (!mounted) return;
      setState(() {
        _scanResult = result;
        _busy = false;
      });
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(err.message)));
    }
  }

  Future<void> _openIssueDialog({String? prefillBarcode}) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<LibraryRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final barcodeCtrl = TextEditingController(text: prefillBarcode ?? '');
    final borrowerCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Issue Book'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: barcodeCtrl,
              decoration: const InputDecoration(
                labelText: 'Copy Barcode / Accession No *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: borrowerCtrl,
              decoration: const InputDecoration(
                labelText: 'Admission No / Employee ID / Email *',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Issue Book')),
        ],
      ),
    );
    if (ok == true &&
        barcodeCtrl.text.trim().isNotEmpty &&
        borrowerCtrl.text.trim().isNotEmpty) {
      setState(() => _busy = true);
      try {
        await repo.issueBook(
          session,
          barcodeOrCopyId: barcodeCtrl.text,
          borrowerCodeOrId: borrowerCtrl.text,
        );
        if (mounted) {
          setState(() => _busy = false);
          messenger.showSnackBar(const SnackBar(content: Text('Book issued successfully.')));
          await _load();
        }
      } on ApiException catch (err) {
        if (mounted) {
          setState(() => _busy = false);
          messenger.showSnackBar(SnackBar(content: Text(err.message)));
        }
      }
    }
    barcodeCtrl.dispose();
    borrowerCtrl.dispose();
  }

  Future<void> _returnLoan(LibraryLoanItem loan) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null || _busy) return;
    final repo = context.read<LibraryRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final paidCtrl = TextEditingController(
      text: loan.outstandingFine > 0 ? loan.outstandingFine.toStringAsFixed(2) : '0',
    );
    String mode = 'CASH';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Return Book'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${loan.bookTitle} (${loan.accessionNumber})'),
            if (loan.liveFinePreview > 0) ...[
              const SizedBox(height: 8),
              Text('Overdue Fine Due: ₹${loan.outstandingFine.toStringAsFixed(2)}'),
              const SizedBox(height: 8),
              TextField(
                controller: paidCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Fine Paid Amount',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: mode,
                decoration: const InputDecoration(
                  labelText: 'Payment Mode',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                  DropdownMenuItem(value: 'UPI', child: Text('UPI / QR')),
                  DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank Transfer')),
                  DropdownMenuItem(value: 'WAIVED', child: Text('Waived')),
                ],
                onChanged: (v) {
                  if (v != null) mode = v;
                },
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm Return')),
        ],
      ),
    );
    if (ok == true) {
      final paid = double.tryParse(paidCtrl.text.trim()) ?? 0;
      setState(() => _busy = true);
      try {
        await repo.returnBook(
          session,
          loanId: loan.id,
          finePaidAmount: mode == 'WAIVED' ? 0 : paid,
          fineWaivedAmount: mode == 'WAIVED' ? paid : 0,
          finePaymentMode: paid > 0 ? mode : null,
        );
        if (mounted) {
          setState(() => _busy = false);
          messenger.showSnackBar(const SnackBar(content: Text('Book returned.')));
          await _load();
        }
      } on ApiException catch (err) {
        if (mounted) {
          setState(() => _busy = false);
          messenger.showSnackBar(SnackBar(content: Text(err.message)));
        }
      }
    }
    paidCtrl.dispose();
  }

  Future<void> _renewLoan(LibraryLoanItem loan) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null || _busy) return;
    final repo = context.read<LibraryRepository>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await repo.renewBook(session, loan.id);
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(const SnackBar(content: Text('Loan renewed.')));
      await _load();
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(err.message)));
    }
  }

  Future<void> _openAddBookSheet({String? prefillIsbn}) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<LibraryRepository>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddBookSheet(
        session: session,
        repo: repo,
        options: _options,
        initialIsbn: prefillIsbn,
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Book added to catalog.')));
      await _load();
    }
  }

  Future<void> _openBookDetailSheet(LibraryBookItem book, bool canCatalog, bool canCirculate) async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<LibraryRepository>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.9,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text(book.title, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              '${book.authors} · ${book.category}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            if (book.isbn13.isNotEmpty || book.rackLocation.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                [
                  if (book.isbn13.isNotEmpty) 'ISBN ${book.isbn13}',
                  if (book.rackLocation.isNotEmpty) 'Rack ${book.rackLocation}',
                ].join(' · '),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 12),
            if (canCatalog)
              FilledButton.tonalIcon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _addCopyPrompt(book, session, repo);
                },
                icon: const Icon(Icons.add),
                label: const Text('Add Copy'),
              ),
            const SizedBox(height: 12),
            Text(
              'Copies (${book.availableCount}/${book.totalCopies} available)',
              style: Theme.of(ctx).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final c in book.copies)
              Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${c.accessionNumber} · ${c.barcodeValue}'),
                  subtitle: Text('${c.status} · Condition: ${c.condition}'),
                  trailing: canCirculate && c.isAvailable
                      ? TextButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openIssueDialog(prefillBarcode: c.barcodeValue);
                          },
                          child: const Text('Issue'),
                        )
                      : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _addCopyPrompt(
    LibraryBookItem book,
    Session session,
    LibraryRepository repo,
  ) async {
    final qtyCtrl = TextEditingController(text: '1');
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add Copies — ${book.title}'),
        content: TextField(
          controller: qtyCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Quantity (1–100)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Generate')),
        ],
      ),
    );
    if (ok == true) {
      final qty = int.tryParse(qtyCtrl.text.trim()) ?? 1;
      try {
        await repo.addCopies(session, book.id, quantity: qty.clamp(1, 100));
        if (mounted) {
          messenger.showSnackBar(const SnackBar(content: Text('Copies added.')));
          await _load();
        }
      } on ApiException catch (err) {
        if (mounted) messenger.showSnackBar(SnackBar(content: Text(err.message)));
      }
    }
    qtyCtrl.dispose();
  }

  Future<void> _openSettingsSheet() async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<LibraryRepository>();
    final s = _options.settings;
    final prefixCtrl = TextEditingController(text: s.accessionPrefix);
    final stuMaxCtrl = TextEditingController(text: '${s.studentMaxBooks}');
    final stuDaysCtrl = TextEditingController(text: '${s.studentLoanDays}');
    final staffMaxCtrl = TextEditingController(text: '${s.staffMaxBooks}');
    final staffDaysCtrl = TextEditingController(text: '${s.staffLoanDays}');
    final fineCtrl = TextEditingController(text: s.finePerDay.toStringAsFixed(0));
    bool allowRes = s.allowReservations;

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
                  'Library Policy Settings',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: prefixCtrl,
                  decoration: const InputDecoration(labelText: 'Accession Prefix', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: stuMaxCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Student Max Books', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: stuDaysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Student Loan Days', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: staffMaxCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Staff Max Books', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: staffDaysCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Staff Loan Days', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fineCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Fine Per Day (₹)', border: OutlineInputBorder()),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Allow Book Reservations'),
                  value: allowRes,
                  onChanged: (v) => setModalState(() => allowRes = v),
                ),
                FilledButton(
                  onPressed: () async {
                    try {
                      await repo.updateSettings(session, {
                        'accessionPrefix': prefixCtrl.text.trim().toUpperCase(),
                        'accessionPadding': s.accessionPadding,
                        'studentMaxBooks': int.tryParse(stuMaxCtrl.text.trim()) ?? s.studentMaxBooks,
                        'studentLoanDays': int.tryParse(stuDaysCtrl.text.trim()) ?? s.studentLoanDays,
                        'staffMaxBooks': int.tryParse(staffMaxCtrl.text.trim()) ?? s.staffMaxBooks,
                        'staffLoanDays': int.tryParse(staffDaysCtrl.text.trim()) ?? s.staffLoanDays,
                        'maxRenewals': s.maxRenewals,
                        'graceDays': s.graceDays,
                        'finePerDay': double.tryParse(fineCtrl.text.trim()) ?? s.finePerDay,
                        'allowReservations': allowRes,
                        'holdExpiryHours': s.holdExpiryHours,
                      });
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } on ApiException catch (err) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(err.message)));
                      }
                    }
                  },
                  child: const Text('Save Settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    prefixCtrl.dispose();
    stuMaxCtrl.dispose();
    stuDaysCtrl.dispose();
    staffMaxCtrl.dispose();
    staffDaysCtrl.dispose();
    fineCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved.')));
      await _load();
    }
  }

  Future<void> _openCreateReservationSheet() async {
    final session = context.read<AuthSessionCubit>().state.session;
    if (session == null) return;
    final repo = context.read<LibraryRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final bookQueryCtrl = TextEditingController();
    final memberQueryCtrl = TextEditingController();
    List<LibraryBookItem> foundBooks = const [];
    List<LibraryMemberItem> foundMembers = const [];
    String selectedBookId = '';
    String selectedUserId = '';

    final ok = await showModalBottomSheet<bool>(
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
                Text('New Reservation', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: bookQueryCtrl,
                        decoration: const InputDecoration(hintText: 'Search book title', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () async {
                        final list = await repo.fetchBooks(session, search: bookQueryCtrl.text, limit: 8);
                        if (ctx.mounted) setModalState(() => foundBooks = list);
                      },
                      child: const Text('Find'),
                    ),
                  ],
                ),
                for (final b in foundBooks)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      selectedBookId == b.id
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                    ),
                    title: Text(b.title),
                    onTap: () => setModalState(() => selectedBookId = b.id),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: memberQueryCtrl,
                        decoration: const InputDecoration(hintText: 'Search member name/code', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () async {
                        final list = await repo.fetchMembers(session, search: memberQueryCtrl.text, limit: 8);
                        if (ctx.mounted) setModalState(() => foundMembers = list);
                      },
                      child: const Text('Find'),
                    ),
                  ],
                ),
                for (final m in foundMembers)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      selectedUserId == m.id
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                    ),
                    title: Text('${m.name} (${m.memberCode})'),
                    onTap: () => setModalState(() => selectedUserId = m.id),
                  ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: selectedBookId.isNotEmpty && selectedUserId.isNotEmpty
                      ? () async {
                          try {
                            await repo.createReservation(session, bookId: selectedBookId, userId: selectedUserId);
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } on ApiException catch (err) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(err.message)));
                            }
                          }
                        }
                      : null,
                  child: const Text('Reserve Book'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    bookQueryCtrl.dispose();
    memberQueryCtrl.dispose();
    if (ok == true && mounted) {
      messenger.showSnackBar(const SnackBar(content: Text('Reservation created.')));
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.select((AuthSessionCubit c) => c.state.profile);
    final isCentralAdmin = profile?.isCentralAdmin ?? false;
    final canCatalog = isCentralAdmin || (profile?.hasPermission('library:catalog') ?? false);
    final canCirculate = isCentralAdmin || (profile?.hasPermission('library:circulate') ?? false);
    final canConfigure = isCentralAdmin || (profile?.hasPermission('library:configure') ?? false);
    final canScan = canCatalog || canCirculate;
    final canManageLibrary = canCatalog || canCirculate || canConfigure;
    final availableTabs = [
      if (canScan) (_LibraryTab.scan, 'Scan Desk', Icons.qr_code_scanner_outlined),
      if (!canManageLibrary)
        (_LibraryTab.circulation, 'My Books', Icons.sync_alt_outlined),
      (_LibraryTab.catalog, 'Catalog', Icons.menu_book_outlined),
      if (canManageLibrary)
        (_LibraryTab.circulation, 'Circulation', Icons.sync_alt_outlined),
      if (canManageLibrary) (_LibraryTab.members, 'Members', Icons.badge_outlined),
      if (canCirculate) (_LibraryTab.reservations, 'Reservations', Icons.bookmark_added_outlined),
    ];
    final activeTab = availableTabs.any((entry) => entry.$1 == _tab)
        ? _tab
        : availableTabs.first.$1;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          if (canConfigure)
            IconButton(
              tooltip: 'Library Settings',
              onPressed: _openSettingsSheet,
              icon: const Icon(Icons.settings_outlined),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: _buildFab(canCatalog, canCirculate),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            88 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Row(
              children: [
                Expanded(child: _KpiTile('Titles', '${_options.kpis.totalTitles}')),
                const SizedBox(width: 6),
                Expanded(child: _KpiTile('Available', '${_options.kpis.availableCopies}/${_options.kpis.totalCopies}')),
                const SizedBox(width: 6),
                Expanded(child: _KpiTile('Issued', '${_options.kpis.issuedCount}')),
                const SizedBox(width: 6),
                Expanded(child: _KpiTile('Overdue', '${_options.kpis.overdueCount}', highlight: _options.kpis.overdueCount > 0)),
              ],
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in availableTabs) ...[
                    ChoiceChip(
                      avatar: Icon(entry.$3, size: 16),
                      label: Text(entry.$2),
                      selected: activeTab == entry.$1,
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
            else
              _buildTabBody(theme, colors, activeTab, canCatalog, canCirculate, canManageLibrary),
          ],
        ),
      ),
    );
  }

  Widget? _buildFab(bool canCatalog, bool canCirculate) {
    return switch (_tab) {
      _LibraryTab.catalog when canCatalog => FloatingActionButton.extended(
          onPressed: _openAddBookSheet,
          icon: const Icon(Icons.add),
          label: const Text('Add Book'),
        ),
      _LibraryTab.circulation when canCirculate => FloatingActionButton.extended(
          onPressed: () => _openIssueDialog(),
          icon: const Icon(Icons.outbound_outlined),
          label: const Text('Issue Book'),
        ),
      _LibraryTab.reservations when canCirculate => FloatingActionButton.extended(
          onPressed: _openCreateReservationSheet,
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('Reserve'),
        ),
      _ => null,
    };
  }

  Widget _buildTabBody(
    ThemeData theme,
    ColorScheme colors,
    _LibraryTab activeTab,
    bool canCatalog,
    bool canCirculate,
    bool canManageLibrary,
  ) {
    switch (activeTab) {
      case _LibraryTab.scan:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _scanCtrl,
                    decoration: InputDecoration(
                      labelText: 'Barcode / Accession / Member ID / ISBN',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      isDense: true,
                    ),
                    onSubmitted: (_) => _runScan(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : _runScan,
                  child: const Text('Lookup'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_scanResult != null) _buildScanResultCard(_scanResult!, canCatalog, canCirculate),
          ],
        );

      case _LibraryTab.catalog:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _bookSearchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search title, author, ISBN, rack',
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
                    value: _bookAvailability,
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All')),
                      DropdownMenuItem(value: 'AVAILABLE', child: Text('Available')),
                      DropdownMenuItem(value: 'OUT_OF_STOCK', child: Text('Out')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _bookAvailability = v);
                        _load();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_books.isEmpty)
              const Card(elevation: 0, child: Padding(padding: EdgeInsets.all(24), child: Text('No books found.')))
            else
              for (final book in _books)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: ListTile(
                    onTap: () => _openBookDetailSheet(book, canCatalog, canCirculate),
                    title: Text(book.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      [
                        book.authors,
                        if (book.rackLocation.isNotEmpty) 'Rack ${book.rackLocation}',
                        if (book.isbn13.isNotEmpty) book.isbn13,
                      ].join(' · '),
                    ),
                    trailing: Chip(
                      label: Text('${book.availableCount}/${book.totalCopies}'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
          ],
        );

      case _LibraryTab.circulation:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final s in ['ALL', 'ISSUED', 'OVERDUE', 'RETURNED', 'LOST', 'DAMAGED']) ...[
                    ChoiceChip(
                      label: Text(s),
                      selected: _loanStatus == s,
                      onSelected: (_) {
                        setState(() => _loanStatus = s);
                        _load();
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _loanSearchCtrl,
              decoration: InputDecoration(
                hintText: canManageLibrary
                    ? 'Search issue no, book, borrower or accession'
                    : 'Search my books by issue no, title or accession',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
              onSubmitted: (_) => _load(),
            ),
            const SizedBox(height: 10),
            if (_loans.isEmpty)
              Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    canManageLibrary
                        ? 'No circulation loans found.'
                        : 'No books issued to you yet.',
                  ),
                ),
              )
            else
              for (final loan in _loans)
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
                                loan.bookTitle,
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            Text(
                              loan.isOverdue ? 'OVERDUE (${loan.daysOverdue}d)' : loan.status,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: loan.isOverdue ? colors.error : colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          canManageLibrary
                              ? '${loan.borrowerName} (${loan.borrowerCode}) · ${loan.accessionNumber} · Due ${loan.dueDate}'
                              : '${loan.accessionNumber} · Due ${loan.dueDate}',
                          style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        if (loan.outstandingFine > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Unpaid Fine: ₹${loan.outstandingFine.toStringAsFixed(2)}',
                            style: theme.textTheme.labelMedium?.copyWith(color: colors.error),
                          ),
                        ],
                        if (canCirculate && loan.isIssued) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              OutlinedButton(
                                onPressed: _busy ? null : () => _renewLoan(loan),
                                child: const Text('Renew'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: _busy ? null : () => _returnLoan(loan),
                                child: const Text('Return'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
          ],
        );

      case _LibraryTab.members:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (final t in ['ALL', 'STUDENT', 'STAFF']) ...[
                  ChoiceChip(
                    label: Text(t),
                    selected: _memberType == t,
                    onSelected: (_) {
                      setState(() => _memberType = t);
                      _load();
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _memberSearchCtrl,
              decoration: InputDecoration(
                hintText: 'Search member name, admission no or employee ID',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
              onSubmitted: (_) => _load(),
            ),
            const SizedBox(height: 10),
            if (_members.isEmpty)
              const Card(elevation: 0, child: Padding(padding: EdgeInsets.all(24), child: Text('No members found.')))
            else
              for (final m in _members)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: ListTile(
                    title: Text(m.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    subtitle: Text('${m.memberCode} · ${m.classOrRole}'),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${m.activeLoansCount}/${m.maxBooks} books', style: theme.textTheme.labelMedium),
                        if (m.unpaidFines > 0)
                          Text(
                            'Fine ₹${m.unpaidFines.toStringAsFixed(0)}',
                            style: theme.textTheme.labelSmall?.copyWith(color: colors.error),
                          ),
                      ],
                    ),
                  ),
                ),
          ],
        );

      case _LibraryTab.reservations:
        final session = context.read<AuthSessionCubit>().state.session;
        final repo = context.read<LibraryRepository>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_reservations.isEmpty)
              const Card(elevation: 0, child: Padding(padding: EdgeInsets.all(24), child: Text('No reservations found.')))
            else
              for (final r in _reservations)
                Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: ListTile(
                    title: Text(r.bookTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    subtitle: Text('${r.userName} · ${r.status} · ${r.reservedDate}'),
                    trailing: canCirculate && r.isActive && session != null
                        ? TextButton(
                            onPressed: () async {
                              await repo.cancelReservation(session, r.id);
                              await _load();
                            },
                            child: const Text('Cancel'),
                          )
                        : null,
                  ),
                ),
          ],
        );
    }
  }

  Widget _buildScanResultCard(
    LibraryScanResult res,
    bool canCatalog,
    bool canCirculate,
  ) {
    if (res.matchType == 'NOT_FOUND') {
      return Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('No matching book copy, member, or ISBN found for "${res.code}".'),
        ),
      );
    }
    if (res.matchType == 'COPY' && res.copy != null && res.book != null) {
      return Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(res.book!.title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('${res.copy!.accessionNumber} · ${res.copy!.barcodeValue} · ${res.copy!.status}'),
              const SizedBox(height: 10),
              if (res.activeLoan != null && canCirculate)
                FilledButton(
                  onPressed: () => _returnLoan(res.activeLoan!),
                  child: Text('Return (${res.activeLoan!.borrowerName})'),
                )
              else if (res.copy!.isAvailable && canCirculate)
                FilledButton(
                  onPressed: () => _openIssueDialog(prefillBarcode: res.copy!.barcodeValue),
                  child: const Text('Issue This Copy'),
                ),
            ],
          ),
        ),
      );
    }
    if (res.matchType == 'BORROWER' && res.member != null) {
      final m = res.member!;
      return Card(
        elevation: 0,
        child: ListTile(
          title: Text('${m.name} (${m.memberCode})'),
          subtitle: Text('${m.classOrRole} · ${m.activeLoansCount}/${m.maxBooks} active loans'),
          trailing: Text(m.canBorrow ? 'Eligible' : 'Limit reached'),
        ),
      );
    }
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(res.existingBook != null ? res.existingBook!.title : 'ISBN ${res.code}'),
            if (res.existingBook == null && canCatalog) ...[
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => _openAddBookSheet(prefillIsbn: res.code),
                child: const Text('Add Book by ISBN'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AddBookSheet extends StatefulWidget {
  const _AddBookSheet({
    required this.session,
    required this.repo,
    required this.options,
    this.initialIsbn,
  });

  final Session session;
  final LibraryRepository repo;
  final LibraryOptionsData options;
  final String? initialIsbn;

  @override
  State<_AddBookSheet> createState() => _AddBookSheetState();
}

class _AddBookSheetState extends State<_AddBookSheet> {
  late final TextEditingController _isbnCtrl;
  final _titleCtrl = TextEditingController();
  final _authorsCtrl = TextEditingController();
  final _publisherCtrl = TextEditingController();
  final _rackCtrl = TextEditingController();
  final _copiesCtrl = TextEditingController(text: '1');
  String _category = 'TEXTBOOK';
  bool _lookingUp = false;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _isbnCtrl = TextEditingController(text: widget.initialIsbn ?? '');
    if (widget.options.categories.isNotEmpty) {
      _category = widget.options.categories.first.value;
    }
  }

  @override
  void dispose() {
    _isbnCtrl.dispose();
    _titleCtrl.dispose();
    _authorsCtrl.dispose();
    _publisherCtrl.dispose();
    _rackCtrl.dispose();
    _copiesCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookupIsbn() async {
    final raw = _isbnCtrl.text.trim();
    if (raw.length < 10 || _lookingUp) return;
    setState(() {
      _lookingUp = true;
      _error = '';
    });
    try {
      final res = await widget.repo.lookupIsbn(widget.session, raw);
      if (!mounted) return;
      setState(() {
        _lookingUp = false;
        if (res.found) {
          _titleCtrl.text = res.title;
          if (res.authors.isNotEmpty) _authorsCtrl.text = res.authors;
          if (res.publisher.isNotEmpty) _publisherCtrl.text = res.publisher;
          _category = res.category;
        } else {
          _error = 'No metadata found for this ISBN. Enter details manually.';
        }
      });
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _lookingUp = false;
        _error = err.message;
      });
    }
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Book title is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      final cleanIsbn = _isbnCtrl.text.replaceAll(RegExp(r'[^0-9Xx]'), '');
      await widget.repo.createBook(widget.session, {
        if (cleanIsbn.length == 13) 'isbn13': cleanIsbn,
        if (cleanIsbn.length == 10) 'isbn10': cleanIsbn,
        'title': _titleCtrl.text.trim(),
        'authors': _authorsCtrl.text.trim().isEmpty ? 'Unknown' : _authorsCtrl.text.trim(),
        if (_publisherCtrl.text.trim().isNotEmpty) 'publisher': _publisherCtrl.text.trim(),
        if (_rackCtrl.text.trim().isNotEmpty) 'rackLocation': _rackCtrl.text.trim(),
        'category': _category,
        'initialCopies': (int.tryParse(_copiesCtrl.text.trim()) ?? 1).clamp(1, 100),
      });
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
    final cats = widget.options.categories.isNotEmpty
        ? widget.options.categories
        : const [LibraryOptionItem(value: 'TEXTBOOK', label: 'Textbook')];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add Book & Copies', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _isbnCtrl,
                    decoration: const InputDecoration(labelText: 'ISBN-10 / ISBN-13 (optional)', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _lookingUp ? null : _lookupIsbn,
                  child: Text(_lookingUp ? '...' : 'ISBN Lookup'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Book Title *', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _authorsCtrl,
              decoration: const InputDecoration(labelText: 'Authors', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: cats.any((c) => c.value == _category) ? _category : cats.first.value,
              decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
              items: [
                for (final c in cats) DropdownMenuItem(value: c.value, child: Text(c.label)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _rackCtrl,
                    decoration: const InputDecoration(labelText: 'Rack Location', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _copiesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Initial Copies', border: OutlineInputBorder()),
                  ),
                ),
              ],
            ),
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(_error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Add to Catalog'),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile(this.label, this.value, {this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: (highlight ? colors.error : colors.outlineVariant).withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: highlight ? colors.error : null,
              ),
            ),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
