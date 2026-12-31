import 'package:equatable/equatable.dart';

class PayrollLineItem extends Equatable {
  const PayrollLineItem({required this.name, required this.amount});

  factory PayrollLineItem.fromJson(Map<String, Object?> json) {
    return PayrollLineItem(
      name: json['name']?.toString() ?? '',
      amount: _toDouble(json['amount']),
    );
  }

  final String name;
  final double amount;

  @override
  List<Object?> get props => [name, amount];
}

class PayrollBreakdown extends Equatable {
  const PayrollBreakdown({
    this.days = 0,
    this.unpaid = 0,
    this.payable,
    this.divisor,
    this.wage = '',
    this.overtime = 0,
    this.units = 0,
    this.hours = 0,
    this.earnings = const [],
    this.deductions = const [],
    this.employer = const [],
  });

  factory PayrollBreakdown.fromJson(Map<String, Object?> json) {
    return PayrollBreakdown(
      days: _toDouble(json['days']),
      unpaid: _toDouble(json['unpaid']),
      payable: json['payable'] == null ? null : _toDouble(json['payable']),
      divisor: json['divisor'] == null ? null : _toDouble(json['divisor']),
      wage: json['wage']?.toString() ?? '',
      overtime: _toDouble(json['overtime']),
      units: _toDouble(json['units']),
      hours: _toDouble(json['hours']),
      earnings: _parseLines(json['earnings']),
      deductions: _parseLines(json['deductions']),
      employer: _parseLines(json['employer']),
    );
  }

  final double days;
  final double unpaid;
  final double? payable;
  final double? divisor;
  final String wage;
  final double overtime;
  final double units;
  final double hours;
  final List<PayrollLineItem> earnings;
  final List<PayrollLineItem> deductions;
  final List<PayrollLineItem> employer;

  double get displayPayable => payable ?? (days - unpaid);
  double get displayDivisor => divisor ?? days;

  static List<PayrollLineItem> _parseLines(Object? raw) {
    if (raw is! List<Object?>) return const [];
    return [
      for (final item in raw)
        if (item is Map<String, Object?>) PayrollLineItem.fromJson(item),
    ];
  }

  @override
  List<Object?> get props => [
        days,
        unpaid,
        payable,
        divisor,
        wage,
        overtime,
        units,
        hours,
        earnings,
        deductions,
        employer,
      ];
}

class PayslipRecord extends Equatable {
  const PayslipRecord({
    required this.id,
    required this.staffId,
    required this.period,
    required this.gross,
    required this.deductions,
    required this.net,
    required this.status,
    this.breakdown = const PayrollBreakdown(),
  });

  factory PayslipRecord.fromJson(Map<String, Object?> json) {
    return PayslipRecord(
      id: json['id']?.toString() ?? '',
      staffId: json['staffId']?.toString() ?? '',
      period: json['period']?.toString() ?? '',
      gross: _toDouble(json['gross']),
      deductions: _toDouble(json['deductions']),
      net: _toDouble(json['net']),
      status: json['status']?.toString() ?? 'PAID',
      breakdown: json['breakdown'] is Map<String, Object?>
          ? PayrollBreakdown.fromJson(json['breakdown']! as Map<String, Object?>)
          : const PayrollBreakdown(),
    );
  }

  final String id;
  final String staffId;
  final String period;
  final double gross;
  final double deductions;
  final double net;
  final String status;
  final PayrollBreakdown breakdown;

  @override
  List<Object?> get props => [id, staffId, period, gross, deductions, net, status, breakdown];
}

class SalaryStructureItem extends Equatable {
  const SalaryStructureItem({
    required this.id,
    required this.name,
    required this.calculation,
    required this.value,
    this.formula = '',
  });

  factory SalaryStructureItem.fromJson(Map<String, Object?> json) {
    return SalaryStructureItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      calculation: json['calculation']?.toString() ?? 'FIXED',
      value: _toDouble(json['value']),
      formula: json['formula']?.toString() ?? '',
    );
  }

  final String id;
  final String name;
  final String calculation;
  final double value;
  final String formula;

  @override
  List<Object?> get props => [id, name, calculation, value, formula];
}

class SalaryStructureRecord extends Equatable {
  const SalaryStructureRecord({
    required this.id,
    required this.staffId,
    required this.effective,
    required this.basic,
    this.previewGross = 0,
    this.previewDeductions = 0,
    this.previewNet = 0,
    this.bank = '',
    this.maskedAccount = '',
    this.regime = '',
    this.wageBasis = 'MONTHLY',
    this.items = const [],
  });

  factory SalaryStructureRecord.fromJson(Map<String, Object?> json) {
    final preview = json['preview'] is Map<String, Object?>
        ? json['preview']! as Map<String, Object?>
        : const <String, Object?>{};
    final terms = json['terms'] is Map<String, Object?>
        ? json['terms']! as Map<String, Object?>
        : const <String, Object?>{};
    final rawItems = json['items'];
    return SalaryStructureRecord(
      id: json['id']?.toString() ?? '',
      staffId: json['staffId']?.toString() ?? '',
      effective: json['effective']?.toString() ?? '',
      basic: _toDouble(json['basic']),
      previewGross: _toDouble(preview['gross']),
      previewDeductions: _toDouble(preview['deductions']),
      previewNet: _toDouble(preview['net']),
      bank: json['bank']?.toString() ?? '',
      maskedAccount: json['masked']?.toString() ?? '',
      regime: json['regime']?.toString() ?? '',
      wageBasis: terms['wage']?.toString() ?? 'MONTHLY',
      items: rawItems is List<Object?>
          ? [
              for (final item in rawItems)
                if (item is Map<String, Object?>) SalaryStructureItem.fromJson(item),
            ]
          : const [],
    );
  }

  final String id;
  final String staffId;
  final String effective;
  final double basic;
  final double previewGross;
  final double previewDeductions;
  final double previewNet;
  final String bank;
  final String maskedAccount;
  final String regime;
  final String wageBasis;
  final List<SalaryStructureItem> items;

  @override
  List<Object?> get props => [
        id,
        staffId,
        effective,
        basic,
        previewGross,
        previewDeductions,
        previewNet,
        bank,
        maskedAccount,
        regime,
        wageBasis,
        items,
      ];
}

class PayrollAdjustmentRecord extends Equatable {
  const PayrollAdjustmentRecord({
    required this.id,
    required this.staffId,
    required this.kind,
    required this.period,
    required this.amount,
    required this.status,
    this.installment = 0,
    this.remaining = 0,
    this.reason = '',
  });

  factory PayrollAdjustmentRecord.fromJson(Map<String, Object?> json) {
    return PayrollAdjustmentRecord(
      id: json['id']?.toString() ?? '',
      staffId: json['staffId']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      period: json['period']?.toString() ?? '',
      amount: _toDouble(json['amount']),
      installment: _toDouble(json['installment']),
      remaining: _toDouble(json['remaining']),
      reason: json['reason']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
    );
  }

  final String id;
  final String staffId;
  final String kind;
  final String period;
  final double amount;
  final double installment;
  final double remaining;
  final String reason;
  final String status;

  bool get isLoan => kind == 'LOAN';

  @override
  List<Object?> get props => [id, staffId, kind, period, amount, installment, remaining, reason, status];
}

class PayrollDocumentRecord extends Equatable {
  const PayrollDocumentRecord({
    required this.id,
    required this.name,
    this.createdAt = '',
  });

  factory PayrollDocumentRecord.fromJson(Map<String, Object?> json) {
    final rawDate = json['createdAt']?.toString() ?? '';
    return PayrollDocumentRecord(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Document.pdf',
      createdAt: rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate,
    );
  }

  final String id;
  final String name;
  final String createdAt;

  @override
  List<Object?> get props => [id, name, createdAt];
}

class PayrollLeaveBalance extends Equatable {
  const PayrollLeaveBalance({
    required this.leaveTypeId,
    required this.name,
    required this.annualLimit,
    required this.usedDays,
    required this.pendingDays,
    required this.encashedDays,
    required this.remainingDays,
  });

  factory PayrollLeaveBalance.fromJson(Map<String, Object?> json) {
    return PayrollLeaveBalance(
      leaveTypeId: json['leaveTypeId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      annualLimit: _toDouble(json['annualLimit']),
      usedDays: _toDouble(json['usedDays']),
      pendingDays: _toDouble(json['pendingDays']),
      encashedDays: _toDouble(json['encashedDays']),
      remainingDays: _toDouble(json['remainingDays']),
    );
  }

  final String leaveTypeId;
  final String name;
  final double annualLimit;
  final double usedDays;
  final double pendingDays;
  final double encashedDays;
  final double remainingDays;

  @override
  List<Object?> get props => [
        leaveTypeId,
        name,
        annualLimit,
        usedDays,
        pendingDays,
        encashedDays,
        remainingDays,
      ];
}

class MyPayrollData extends Equatable {
  const MyPayrollData({
    this.school = '',
    this.year = 2026,
    this.period = '',
    this.slips = const [],
    this.structures = const [],
    this.adjustments = const [],
    this.documents = const [],
    this.balances = const [],
  });

  factory MyPayrollData.fromJson(Map<String, Object?> json) {
    return MyPayrollData(
      school: json['school']?.toString() ?? '',
      year: _toInt(json['year'], fallback: DateTime.now().year),
      period: json['period']?.toString() ?? '',
      slips: _parseList(json['slips'], PayslipRecord.fromJson),
      structures: _parseList(json['structures'], SalaryStructureRecord.fromJson),
      adjustments: _parseList(json['adjustments'], PayrollAdjustmentRecord.fromJson),
      documents: _parseList(json['documents'], PayrollDocumentRecord.fromJson),
      balances: _parseList(json['balances'], PayrollLeaveBalance.fromJson),
    );
  }

  final String school;
  final int year;
  final String period;
  final List<PayslipRecord> slips;
  final List<SalaryStructureRecord> structures;
  final List<PayrollAdjustmentRecord> adjustments;
  final List<PayrollDocumentRecord> documents;
  final List<PayrollLeaveBalance> balances;

  double get latestNet => slips.isNotEmpty ? slips.first.net : 0;

  double get earnedThisFy {
    final start = '$year-04';
    return slips
        .where((s) => s.period.compareTo(start) >= 0 && (period.isEmpty || s.period.compareTo(period) <= 0))
        .fold(0, (sum, s) => sum + s.net);
  }

  double get totalRemainingLeave => balances.fold(0, (sum, b) => sum + b.remainingDays);

  List<PayrollAdjustmentRecord> get increments =>
      adjustments.where((a) => !a.isLoan).toList(growable: false);

  List<PayrollAdjustmentRecord> get advances =>
      adjustments.where((a) => a.isLoan).toList(growable: false);

  static List<T> _parseList<T>(Object? raw, T Function(Map<String, Object?>) fromJson) {
    if (raw is! List<Object?>) return const [];
    return [
      for (final item in raw)
        if (item is Map<String, Object?>) fromJson(item),
    ];
  }

  @override
  List<Object?> get props => [school, year, period, slips, structures, adjustments, documents, balances];
}

double _toDouble(Object? raw) {
  if (raw is num) return raw.toDouble();
  return double.tryParse(raw?.toString() ?? '') ?? 0;
}

int _toInt(Object? raw, {int fallback = 0}) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  return int.tryParse(raw?.toString() ?? '') ?? fallback;
}
