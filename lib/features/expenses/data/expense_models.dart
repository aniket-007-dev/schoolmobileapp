import 'package:equatable/equatable.dart';

class ExpenseOptionItem extends Equatable {
  const ExpenseOptionItem({required this.value, required this.label});

  factory ExpenseOptionItem.fromJson(Map<String, Object?> json) {
    final value = json['value']?.toString() ?? '';
    return ExpenseOptionItem(
      value: value,
      label: json['label']?.toString() ?? value,
    );
  }

  final String value;
  final String label;

  @override
  List<Object?> get props => [value, label];
}

class ExpenseLocationOption extends Equatable {
  const ExpenseLocationOption({
    required this.id,
    required this.name,
    this.code = '',
    this.isPrimary = false,
  });

  factory ExpenseLocationOption.fromJson(Map<String, Object?> json) {
    return ExpenseLocationOption(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      isPrimary: json['isPrimary'] == true,
    );
  }

  final String id;
  final String name;
  final String code;
  final bool isPrimary;

  @override
  List<Object?> get props => [id, name, code, isPrimary];
}

class ExpenseCapabilities extends Equatable {
  const ExpenseCapabilities({
    this.canViewAll = false,
    this.canApprove = false,
    this.canPay = false,
    this.canClaim = false,
    this.canClaimForAny = false,
  });

  factory ExpenseCapabilities.fromJson(Map<String, Object?> json) {
    return ExpenseCapabilities(
      canViewAll: json['canViewAll'] == true,
      canApprove: json['canApprove'] == true,
      canPay: json['canPay'] == true,
      canClaim: json['canClaim'] == true,
      canClaimForAny: json['canClaimForAny'] == true,
    );
  }

  final bool canViewAll;
  final bool canApprove;
  final bool canPay;
  final bool canClaim;
  final bool canClaimForAny;

  @override
  List<Object?> get props => [canViewAll, canApprove, canPay, canClaim, canClaimForAny];
}

class ExpenseOptionsData extends Equatable {
  const ExpenseOptionsData({
    this.categories = const [],
    this.paymentModes = const [],
    this.reimbursementMethods = const [],
    this.locations = const [],
    this.capabilities = const ExpenseCapabilities(),
  });

  factory ExpenseOptionsData.fromJson(Map<String, Object?> json) {
    return ExpenseOptionsData(
      categories: _parseOptions(json['categories']),
      paymentModes: _parseOptions(json['paymentModes']),
      reimbursementMethods: _parseOptions(json['reimbursementMethods']),
      locations: _parseLocations(json['locations']),
      capabilities: json['capabilities'] is Map<String, Object?>
          ? ExpenseCapabilities.fromJson(json['capabilities']! as Map<String, Object?>)
          : const ExpenseCapabilities(),
    );
  }

  final List<ExpenseOptionItem> categories;
  final List<ExpenseOptionItem> paymentModes;
  final List<ExpenseOptionItem> reimbursementMethods;
  final List<ExpenseLocationOption> locations;
  final ExpenseCapabilities capabilities;

  String labelForCategory(String value) {
    for (final item in categories) {
      if (item.value == value) return item.label;
    }
    return value.replaceAll('_', ' ');
  }

  String labelForPaymentMode(String value) {
    for (final item in paymentModes) {
      if (item.value == value) return item.label;
    }
    return value.replaceAll('_', ' ');
  }

  String labelForReimbursementMethod(String value) {
    for (final item in reimbursementMethods) {
      if (item.value == value) return item.label;
    }
    return value.replaceAll('_', ' ');
  }

  static List<ExpenseOptionItem> _parseOptions(Object? raw) {
    if (raw is! List<Object?>) return const [];
    return [
      for (final item in raw)
        if (item is Map<String, Object?>) ExpenseOptionItem.fromJson(item),
    ];
  }

  static List<ExpenseLocationOption> _parseLocations(Object? raw) {
    if (raw is! List<Object?>) return const [];
    return [
      for (final item in raw)
        if (item is Map<String, Object?>) ExpenseLocationOption.fromJson(item),
    ];
  }

  @override
  List<Object?> get props => [
        categories,
        paymentModes,
        reimbursementMethods,
        locations,
        capabilities,
      ];
}

class ExpenseClaimSummary extends Equatable {
  const ExpenseClaimSummary({
    this.awaitingApprovalAmount = 0,
    this.awaitingApprovalCount = 0,
    this.approvedUnpaidAmount = 0,
    this.approvedUnpaidCount = 0,
    this.reimbursedAmount = 0,
    this.reimbursedCount = 0,
    this.countsByStatus = const {},
  });

  factory ExpenseClaimSummary.fromJson(Map<String, Object?> json) {
    final rawCounts = json['countsByStatus'];
    final counts = <String, int>{};
    if (rawCounts is Map<String, Object?>) {
      for (final entry in rawCounts.entries) {
        counts[entry.key] = _toInt(entry.value);
      }
    }
    return ExpenseClaimSummary(
      awaitingApprovalAmount: _toDouble(json['awaitingApprovalAmount']),
      awaitingApprovalCount: _toInt(json['awaitingApprovalCount']),
      approvedUnpaidAmount: _toDouble(json['approvedUnpaidAmount']),
      approvedUnpaidCount: _toInt(json['approvedUnpaidCount']),
      reimbursedAmount: _toDouble(json['reimbursedAmount']),
      reimbursedCount: _toInt(json['reimbursedCount']),
      countsByStatus: counts,
    );
  }

  final double awaitingApprovalAmount;
  final int awaitingApprovalCount;
  final double approvedUnpaidAmount;
  final int approvedUnpaidCount;
  final double reimbursedAmount;
  final int reimbursedCount;
  final Map<String, int> countsByStatus;

  @override
  List<Object?> get props => [
        awaitingApprovalAmount,
        awaitingApprovalCount,
        approvedUnpaidAmount,
        approvedUnpaidCount,
        reimbursedAmount,
        reimbursedCount,
        countsByStatus,
      ];
}

class ExpenseClaimRecord extends Equatable {
  const ExpenseClaimRecord({
    required this.id,
    required this.claimNumber,
    required this.employeeId,
    required this.title,
    required this.category,
    required this.expenseDate,
    required this.amount,
    required this.paymentMode,
    required this.description,
    required this.status,
    this.currency = 'INR',
    this.locationId = '',
    this.locationName = '',
    this.merchantName = '',
    this.receiptNumber = '',
    this.receiptUrl = '',
    this.reviewNote = '',
    this.rejectionReason = '',
    this.reimbursementMethod = '',
    this.reimbursementRef = '',
    this.submittedAt = '',
    this.reviewedAt = '',
    this.reimbursedAt = '',
    this.reviewedByName = '',
    this.reimbursedByName = '',
  });

  factory ExpenseClaimRecord.fromJson(Map<String, Object?> json) {
    final location = json['location'];
    final reviewedBy = json['reviewedBy'];
    final reimbursedBy = json['reimbursedBy'];
    return ExpenseClaimRecord(
      id: json['id']?.toString() ?? '',
      claimNumber: json['claimNumber']?.toString() ?? '',
      employeeId: json['employeeId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      category: json['category']?.toString() ?? 'OTHER',
      expenseDate: _isoDate(json['expenseDate']),
      amount: _toDouble(json['amount']),
      currency: json['currency']?.toString() ?? 'INR',
      locationId: json['locationId']?.toString() ?? '',
      locationName: location is Map<String, Object?> ? (location['name']?.toString() ?? '') : '',
      paymentMode: json['paymentMode']?.toString() ?? 'PERSONAL_UPI',
      merchantName: json['merchantName']?.toString() ?? '',
      receiptNumber: json['receiptNumber']?.toString() ?? '',
      receiptUrl: json['receiptUrl']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'DRAFT',
      reviewNote: json['reviewNote']?.toString() ?? '',
      rejectionReason: json['rejectionReason']?.toString() ?? '',
      reimbursementMethod: json['reimbursementMethod']?.toString() ?? '',
      reimbursementRef: json['reimbursementRef']?.toString() ?? '',
      submittedAt: _isoDate(json['submittedAt']),
      reviewedAt: _isoDate(json['reviewedAt']),
      reimbursedAt: _isoDate(json['reimbursedAt']),
      reviewedByName: _fullName(reviewedBy),
      reimbursedByName: _fullName(reimbursedBy),
    );
  }

  final String id;
  final String claimNumber;
  final String employeeId;
  final String title;
  final String category;
  final String expenseDate;
  final double amount;
  final String currency;
  final String locationId;
  final String locationName;
  final String paymentMode;
  final String merchantName;
  final String receiptNumber;
  final String receiptUrl;
  final String description;
  final String status;
  final String reviewNote;
  final String rejectionReason;
  final String reimbursementMethod;
  final String reimbursementRef;
  final String submittedAt;
  final String reviewedAt;
  final String reimbursedAt;
  final String reviewedByName;
  final String reimbursedByName;

  bool get isDraft => status == 'DRAFT';
  bool get isRejected => status == 'REJECTED';
  bool get isEditable => isDraft || isRejected;

  @override
  List<Object?> get props => [
        id,
        claimNumber,
        employeeId,
        title,
        category,
        expenseDate,
        amount,
        currency,
        locationId,
        locationName,
        paymentMode,
        merchantName,
        receiptNumber,
        receiptUrl,
        description,
        status,
        reviewNote,
        rejectionReason,
        reimbursementMethod,
        reimbursementRef,
        submittedAt,
        reviewedAt,
        reimbursedAt,
        reviewedByName,
        reimbursedByName,
      ];
}

class ExpenseClaimsPageData extends Equatable {
  const ExpenseClaimsPageData({
    this.items = const [],
    this.summary = const ExpenseClaimSummary(),
    this.capabilities = const ExpenseCapabilities(),
  });

  factory ExpenseClaimsPageData.fromJson(Map<String, Object?> json) {
    final rawItems = json['items'];
    final items = <ExpenseClaimRecord>[
      if (rawItems is List<Object?>)
        for (final item in rawItems)
          if (item is Map<String, Object?>) ExpenseClaimRecord.fromJson(item),
    ];
    return ExpenseClaimsPageData(
      items: items,
      summary: json['summary'] is Map<String, Object?>
          ? ExpenseClaimSummary.fromJson(json['summary']! as Map<String, Object?>)
          : const ExpenseClaimSummary(),
      capabilities: json['capabilities'] is Map<String, Object?>
          ? ExpenseCapabilities.fromJson(json['capabilities']! as Map<String, Object?>)
          : const ExpenseCapabilities(),
    );
  }

  final List<ExpenseClaimRecord> items;
  final ExpenseClaimSummary summary;
  final ExpenseCapabilities capabilities;

  @override
  List<Object?> get props => [items, summary, capabilities];
}

double _toDouble(Object? raw) {
  if (raw is num) return raw.toDouble();
  return double.tryParse(raw?.toString() ?? '') ?? 0;
}

int _toInt(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  return int.tryParse(raw?.toString() ?? '') ?? 0;
}

String _isoDate(Object? raw) {
  final text = raw?.toString() ?? '';
  if (text.length >= 10 && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(text)) {
    return text.substring(0, 10);
  }
  return text;
}

String _fullName(Object? raw) {
  if (raw is! Map<String, Object?>) return '';
  final first = raw['firstName']?.toString().trim() ?? '';
  final last = raw['lastName']?.toString().trim() ?? '';
  final combined = [first, last].where((s) => s.isNotEmpty).join(' ');
  return combined.isNotEmpty ? combined : (raw['email']?.toString() ?? '');
}
