import 'package:equatable/equatable.dart';

class CertificateTypeOption extends Equatable {
  const CertificateTypeOption({
    required this.value,
    required this.label,
    this.recipients = const ['STUDENT'],
    this.guardian = false,
  });

  factory CertificateTypeOption.fromJson(Map<String, Object?> json) {
    final rawRecipients = json['recipients'];
    return CertificateTypeOption(
      value: (json['value'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      recipients: rawRecipients is List
          ? rawRecipients.map((e) => e.toString()).toList()
          : const ['STUDENT'],
      guardian: json['guardian'] == true,
    );
  }

  final String value;
  final String label;
  final List<String> recipients;
  final bool guardian;

  @override
  List<Object?> get props => [value, label, recipients, guardian];
}

class CertificateSelectOption extends Equatable {
  const CertificateSelectOption({required this.value, required this.label});

  factory CertificateSelectOption.fromJson(Map<String, Object?> json) {
    return CertificateSelectOption(
      value: (json['value'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
    );
  }

  final String value;
  final String label;

  @override
  List<Object?> get props => [value, label];
}

class CertificateOptionsData extends Equatable {
  const CertificateOptionsData({
    this.types = const [],
    this.today = '',
    this.schoolSlug = '',
    this.recipientTypes = const [],
    this.locations = const [],
    this.classes = const [],
    this.templates = const {},
  });

  factory CertificateOptionsData.fromJson(Map<String, Object?> json) {
    final rawTypes = json['types'];
    final rawRecipientTypes = json['recipientTypes'];
    final rawLocations = json['locations'];
    final rawClasses = json['classes'];
    final rawTemplates = json['templates'];

    return CertificateOptionsData(
      types: [
        if (rawTypes is List)
          for (final item in rawTypes)
            if (item is Map<String, Object?>) CertificateTypeOption.fromJson(item),
      ],
      today: (json['today'] ?? '').toString(),
      schoolSlug: (json['schoolSlug'] ?? '').toString(),
      recipientTypes: [
        if (rawRecipientTypes is List)
          for (final item in rawRecipientTypes)
            if (item is Map<String, Object?>) CertificateSelectOption.fromJson(item),
      ],
      locations: [
        if (rawLocations is List)
          for (final item in rawLocations)
            if (item is Map<String, Object?>) CertificateSelectOption.fromJson(item),
      ],
      classes: [
        if (rawClasses is List)
          for (final item in rawClasses)
            if (item is Map<String, Object?>) CertificateSelectOption.fromJson(item),
      ],
      templates: rawTemplates is Map
          ? {
              for (final entry in rawTemplates.entries)
                entry.key.toString(): (entry.value ?? '').toString(),
            }
          : const {},
    );
  }

  final List<CertificateTypeOption> types;
  final String today;
  final String schoolSlug;
  final List<CertificateSelectOption> recipientTypes;
  final List<CertificateSelectOption> locations;
  final List<CertificateSelectOption> classes;
  final Map<String, String> templates;

  @override
  List<Object?> get props => [
        types,
        today,
        schoolSlug,
        recipientTypes,
        locations,
        classes,
        templates,
      ];
}

class CertificateSummary extends Equatable {
  const CertificateSummary({
    this.total = 0,
    this.draft = 0,
    this.issued = 0,
    this.thisMonth = 0,
    this.pendingRequests = 0,
  });

  factory CertificateSummary.fromJson(Map<String, Object?> json) {
    return CertificateSummary(
      total: _asInt(json['total']),
      draft: _asInt(json['draft']),
      issued: _asInt(json['issued']),
      thisMonth: _asInt(json['thisMonth']),
      pendingRequests: _asInt(json['pendingRequests']),
    );
  }

  final int total;
  final int draft;
  final int issued;
  final int thisMonth;
  final int pendingRequests;

  @override
  List<Object?> get props => [total, draft, issued, thisMonth, pendingRequests];
}

class CertificateItem extends Equatable {
  const CertificateItem({
    required this.id,
    required this.type,
    required this.status,
    required this.serial,
    required this.recipientName,
    required this.recipientType,
    this.classLabel = '',
    this.title = '',
    this.documentDate = '',
    this.issuedAt = '',
    this.sentAt = '',
    this.canEmail = true,
    this.hasSignature = false,
  });

  factory CertificateItem.fromJson(Map<String, Object?> json) {
    return CertificateItem(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      status: (json['status'] ?? 'DRAFT').toString(),
      serial: (json['serial'] ?? '').toString(),
      recipientName: (json['recipientName'] ?? json['studentName'] ?? '').toString(),
      recipientType: (json['recipientType'] ?? 'STUDENT').toString(),
      classLabel: (json['classLabel'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      documentDate: _dateOnly(json['documentDate']),
      issuedAt: _dateOnly(json['issuedAt']),
      sentAt: _dateOnly(json['sentAt']),
      canEmail: json['canEmail'] != false,
      hasSignature: json['hasSignature'] == true,
    );
  }

  final String id;
  final String type;
  final String status;
  final String serial;
  final String recipientName;
  final String recipientType;
  final String classLabel;
  final String title;
  final String documentDate;
  final String issuedAt;
  final String sentAt;
  final bool canEmail;
  final bool hasSignature;

  bool get isDraft => status == 'DRAFT';
  bool get isIssued => status == 'ISSUED';
  bool get isEmailed => sentAt.isNotEmpty;

  @override
  List<Object?> get props => [
        id,
        type,
        status,
        serial,
        recipientName,
        recipientType,
        classLabel,
        title,
        documentDate,
        issuedAt,
        sentAt,
        canEmail,
        hasSignature,
      ];
}

class CertificateRequestItem extends Equatable {
  const CertificateRequestItem({
    required this.id,
    required this.type,
    required this.status,
    required this.studentName,
    this.classLabel = '',
    this.purpose = '',
    this.verifiedAt = '',
    this.reviewedAt = '',
    this.reviewNote = '',
  });

  factory CertificateRequestItem.fromJson(Map<String, Object?> json) {
    return CertificateRequestItem(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      studentName: (json['studentName'] ?? '').toString(),
      classLabel: (json['classLabel'] ?? '').toString(),
      purpose: (json['purpose'] ?? '').toString(),
      verifiedAt: _dateOnly(json['verifiedAt']),
      reviewedAt: _dateOnly(json['reviewedAt']),
      reviewNote: (json['reviewNote'] ?? '').toString(),
    );
  }

  final String id;
  final String type;
  final String status;
  final String studentName;
  final String classLabel;
  final String purpose;
  final String verifiedAt;
  final String reviewedAt;
  final String reviewNote;

  bool get isPending => status == 'PENDING';

  @override
  List<Object?> get props => [
        id,
        type,
        status,
        studentName,
        classLabel,
        purpose,
        verifiedAt,
        reviewedAt,
        reviewNote,
      ];
}

class CertificateRecipientItem extends Equatable {
  const CertificateRecipientItem({
    required this.id,
    required this.recipientName,
    this.classLabel = '',
    this.admissionNo = '',
    this.rollNumber = '',
    this.designation = '',
    this.employeeId = '',
  });

  factory CertificateRecipientItem.fromJson(Map<String, Object?> json) {
    return CertificateRecipientItem(
      id: (json['id'] ?? '').toString(),
      recipientName: (json['recipientName'] ?? json['studentName'] ?? '').toString(),
      classLabel: (json['classLabel'] ?? '').toString(),
      admissionNo: (json['admissionNo'] ?? '').toString(),
      rollNumber: (json['rollNumber'] ?? '').toString(),
      designation: (json['designation'] ?? '').toString(),
      employeeId: (json['employeeId'] ?? '').toString(),
    );
  }

  final String id;
  final String recipientName;
  final String classLabel;
  final String admissionNo;
  final String rollNumber;
  final String designation;
  final String employeeId;

  String get subtitle {
    final parts = <String>[
      if (classLabel.isNotEmpty) classLabel,
      if (admissionNo.isNotEmpty) 'Adm $admissionNo',
      if (rollNumber.isNotEmpty) 'Roll $rollNumber',
      if (designation.isNotEmpty) designation,
      if (employeeId.isNotEmpty) employeeId,
    ];
    return parts.join(' · ');
  }

  @override
  List<Object?> get props => [
        id,
        recipientName,
        classLabel,
        admissionNo,
        rollNumber,
        designation,
        employeeId,
      ];
}

class CertificateDocumentData extends Equatable {
  const CertificateDocumentData({
    required this.html,
    required this.schoolName,
    required this.title,
    required this.serial,
    required this.documentDate,
    this.draft = true,
    this.recipientType = 'STUDENT',
    this.templateBody = '',
    this.customTitle = '',
    this.revision = 0,
    this.signatoryName = '',
    this.signatoryTitle = '',
  });

  factory CertificateDocumentData.fromJson(Map<String, Object?> json) {
    final design = json['design'];
    final designMap = design is Map<String, Object?> ? design : const <String, Object?>{};
    return CertificateDocumentData(
      html: (json['html'] ?? '').toString(),
      schoolName: (json['schoolName'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      serial: (json['serial'] ?? '').toString(),
      documentDate: (json['documentDate'] ?? '').toString(),
      draft: json['draft'] != false,
      recipientType: (json['recipientType'] ?? 'STUDENT').toString(),
      templateBody: (json['templateBody'] ?? '').toString(),
      customTitle: (json['customTitle'] ?? '').toString(),
      revision: _asInt(json['revision']),
      signatoryName: (designMap['signatoryName'] ?? '').toString(),
      signatoryTitle: (designMap['signatoryTitle'] ?? '').toString(),
    );
  }

  final String html;
  final String schoolName;
  final String title;
  final String serial;
  final String documentDate;
  final bool draft;
  final String recipientType;
  final String templateBody;
  final String customTitle;
  final int revision;
  final String signatoryName;
  final String signatoryTitle;

  @override
  List<Object?> get props => [
        html,
        schoolName,
        title,
        serial,
        documentDate,
        draft,
        recipientType,
        templateBody,
        customTitle,
        revision,
        signatoryName,
        signatoryTitle,
      ];
}

int _asInt(Object? value) => value is num ? value.toInt() : int.tryParse('${value ?? ''}') ?? 0;

String _dateOnly(Object? raw) {
  final str = (raw ?? '').toString();
  if (str.length >= 10 && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(str)) {
    return str.substring(0, 10);
  }
  return str;
}
