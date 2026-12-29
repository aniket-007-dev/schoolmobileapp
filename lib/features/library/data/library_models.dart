import 'package:equatable/equatable.dart';

class LibraryOptionItem extends Equatable {
  const LibraryOptionItem({required this.value, required this.label});

  factory LibraryOptionItem.fromJson(Map<String, Object?> json) {
    return LibraryOptionItem(
      value: (json['value'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
    );
  }

  final String value;
  final String label;

  @override
  List<Object?> get props => [value, label];
}

class LibraryNamedItem extends Equatable {
  const LibraryNamedItem({required this.id, required this.name, this.extra = ''});

  factory LibraryNamedItem.fromJson(Map<String, Object?> json) {
    final section = (json['section'] ?? '').toString();
    final code = (json['code'] ?? '').toString();
    return LibraryNamedItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      extra: section.isNotEmpty ? section : code,
    );
  }

  final String id;
  final String name;
  final String extra;

  String get displayName => extra.isEmpty ? name : '$name ($extra)';

  @override
  List<Object?> get props => [id, name, extra];
}

class LibrarySettingsModel extends Equatable {
  const LibrarySettingsModel({
    this.accessionPrefix = 'LIB',
    this.accessionPadding = 5,
    this.studentMaxBooks = 3,
    this.studentLoanDays = 14,
    this.staffMaxBooks = 6,
    this.staffLoanDays = 30,
    this.maxRenewals = 2,
    this.graceDays = 0,
    this.finePerDay = 5,
    this.allowReservations = true,
    this.holdExpiryHours = 48,
  });

  factory LibrarySettingsModel.fromJson(Map<String, Object?> json) {
    return LibrarySettingsModel(
      accessionPrefix: (json['accessionPrefix'] ?? 'LIB').toString(),
      accessionPadding: _asInt(json['accessionPadding'], fallback: 5),
      studentMaxBooks: _asInt(json['studentMaxBooks'], fallback: 3),
      studentLoanDays: _asInt(json['studentLoanDays'], fallback: 14),
      staffMaxBooks: _asInt(json['staffMaxBooks'], fallback: 6),
      staffLoanDays: _asInt(json['staffLoanDays'], fallback: 30),
      maxRenewals: _asInt(json['maxRenewals'], fallback: 2),
      graceDays: _asInt(json['graceDays']),
      finePerDay: _asDouble(json['finePerDay'], fallback: 5),
      allowReservations: json['allowReservations'] != false,
      holdExpiryHours: _asInt(json['holdExpiryHours'], fallback: 48),
    );
  }

  final String accessionPrefix;
  final int accessionPadding;
  final int studentMaxBooks;
  final int studentLoanDays;
  final int staffMaxBooks;
  final int staffLoanDays;
  final int maxRenewals;
  final int graceDays;
  final double finePerDay;
  final bool allowReservations;
  final int holdExpiryHours;

  @override
  List<Object?> get props => [
        accessionPrefix,
        accessionPadding,
        studentMaxBooks,
        studentLoanDays,
        staffMaxBooks,
        staffLoanDays,
        maxRenewals,
        graceDays,
        finePerDay,
        allowReservations,
        holdExpiryHours,
      ];
}

class LibraryKpis extends Equatable {
  const LibraryKpis({
    this.totalTitles = 0,
    this.totalCopies = 0,
    this.availableCopies = 0,
    this.issuedCount = 0,
    this.overdueCount = 0,
    this.activeReservations = 0,
    this.unpaidFinesTotal = 0,
  });

  factory LibraryKpis.fromJson(Map<String, Object?> json) {
    return LibraryKpis(
      totalTitles: _asInt(json['totalTitles']),
      totalCopies: _asInt(json['totalCopies']),
      availableCopies: _asInt(json['availableCopies']),
      issuedCount: _asInt(json['issuedCount']),
      overdueCount: _asInt(json['overdueCount']),
      activeReservations: _asInt(json['activeReservations']),
      unpaidFinesTotal: _asDouble(json['unpaidFinesTotal']),
    );
  }

  final int totalTitles;
  final int totalCopies;
  final int availableCopies;
  final int issuedCount;
  final int overdueCount;
  final int activeReservations;
  final double unpaidFinesTotal;

  @override
  List<Object?> get props => [
        totalTitles,
        totalCopies,
        availableCopies,
        issuedCount,
        overdueCount,
        activeReservations,
        unpaidFinesTotal,
      ];
}

class LibraryOptionsData extends Equatable {
  const LibraryOptionsData({
    this.settings = const LibrarySettingsModel(),
    this.kpis = const LibraryKpis(),
    this.categories = const [],
    this.conditions = const [],
    this.finePaymentModes = const [],
    this.locations = const [],
  });

  factory LibraryOptionsData.fromJson(Map<String, Object?> json) {
    return LibraryOptionsData(
      settings: LibrarySettingsModel.fromJson(_asMap(json['settings'])),
      kpis: LibraryKpis.fromJson(_asMap(json['kpis'])),
      categories: _optionsList(json['categories']),
      conditions: _optionsList(json['conditions']),
      finePaymentModes: _optionsList(json['finePaymentModes']),
      locations: [
        if (json['locations'] is List)
          for (final item in json['locations'] as List<Object?>)
            if (item is Map<String, Object?>) LibraryNamedItem.fromJson(item),
      ],
    );
  }

  final LibrarySettingsModel settings;
  final LibraryKpis kpis;
  final List<LibraryOptionItem> categories;
  final List<LibraryOptionItem> conditions;
  final List<LibraryOptionItem> finePaymentModes;
  final List<LibraryNamedItem> locations;

  @override
  List<Object?> get props => [
        settings,
        kpis,
        categories,
        conditions,
        finePaymentModes,
        locations,
      ];
}

class LibraryBookCopy extends Equatable {
  const LibraryBookCopy({
    required this.id,
    required this.accessionNumber,
    required this.barcodeValue,
    required this.status,
    required this.condition,
    this.rackLocation = '',
  });

  factory LibraryBookCopy.fromJson(Map<String, Object?> json) {
    return LibraryBookCopy(
      id: (json['id'] ?? '').toString(),
      accessionNumber: (json['accessionNumber'] ?? '').toString(),
      barcodeValue: (json['barcodeValue'] ?? '').toString(),
      status: (json['status'] ?? 'AVAILABLE').toString(),
      condition: (json['condition'] ?? 'GOOD').toString(),
      rackLocation: (json['rackLocation'] ?? '').toString(),
    );
  }

  final String id;
  final String accessionNumber;
  final String barcodeValue;
  final String status;
  final String condition;
  final String rackLocation;

  bool get isAvailable => status == 'AVAILABLE';

  @override
  List<Object?> get props => [id, accessionNumber, barcodeValue, status, condition, rackLocation];
}

class LibraryBookItem extends Equatable {
  const LibraryBookItem({
    required this.id,
    required this.title,
    required this.authors,
    required this.category,
    this.isbn13 = '',
    this.isbn10 = '',
    this.publisher = '',
    this.callNumber = '',
    this.rackLocation = '',
    this.totalCopies = 0,
    this.availableCount = 0,
    this.issuedCount = 0,
    this.copies = const [],
  });

  factory LibraryBookItem.fromJson(Map<String, Object?> json) {
    final rawCopies = json['copies'];
    final copies = <LibraryBookCopy>[
      if (rawCopies is List)
        for (final c in rawCopies)
          if (c is Map<String, Object?>) LibraryBookCopy.fromJson(c),
    ];
    return LibraryBookItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      authors: (json['authors'] ?? 'Unknown').toString(),
      category: (json['category'] ?? 'OTHER').toString(),
      isbn13: (json['isbn13'] ?? '').toString(),
      isbn10: (json['isbn10'] ?? '').toString(),
      publisher: (json['publisher'] ?? '').toString(),
      callNumber: (json['callNumber'] ?? '').toString(),
      rackLocation: (json['rackLocation'] ?? '').toString(),
      totalCopies: _asInt(json['totalCopies'], fallback: copies.length),
      availableCount: _asInt(
        json['availableCount'],
        fallback: copies.where((c) => c.isAvailable).length,
      ),
      issuedCount: _asInt(json['issuedCount']),
      copies: copies,
    );
  }

  final String id;
  final String title;
  final String authors;
  final String category;
  final String isbn13;
  final String isbn10;
  final String publisher;
  final String callNumber;
  final String rackLocation;
  final int totalCopies;
  final int availableCount;
  final int issuedCount;
  final List<LibraryBookCopy> copies;

  @override
  List<Object?> get props => [
        id,
        title,
        authors,
        category,
        isbn13,
        isbn10,
        publisher,
        callNumber,
        rackLocation,
        totalCopies,
        availableCount,
        issuedCount,
        copies,
      ];
}

class LibraryLoanItem extends Equatable {
  const LibraryLoanItem({
    required this.id,
    required this.issueNumber,
    required this.status,
    required this.dueDate,
    required this.bookTitle,
    required this.accessionNumber,
    required this.barcodeValue,
    required this.borrowerName,
    required this.borrowerCode,
    this.isOverdue = false,
    this.daysOverdue = 0,
    this.outstandingFine = 0,
    this.liveFinePreview = 0,
  });

  factory LibraryLoanItem.fromJson(Map<String, Object?> json) {
    final book = _asMap(json['book']);
    final copy = _asMap(json['copy']);
    final borrower = _asMap(json['borrower']);
    final stu = _asMap(borrower['studentProfile']);
    final emp = _asMap(borrower['employeeProfile']);
    final name = '${borrower['firstName'] ?? ''} ${borrower['lastName'] ?? ''}'.trim();
    final code = (stu['admissionNo'] ?? emp['employeeId'] ?? borrower['email'] ?? '').toString();

    return LibraryLoanItem(
      id: (json['id'] ?? '').toString(),
      issueNumber: (json['issueNumber'] ?? '').toString(),
      status: (json['status'] ?? 'ISSUED').toString(),
      dueDate: (json['dueDate'] ?? '').toString(),
      bookTitle: (book['title'] ?? '').toString(),
      accessionNumber: (copy['accessionNumber'] ?? '').toString(),
      barcodeValue: (copy['barcodeValue'] ?? '').toString(),
      borrowerName: name.isEmpty ? (borrower['email'] ?? 'Member').toString() : name,
      borrowerCode: code,
      isOverdue: json['isOverdue'] == true,
      daysOverdue: _asInt(json['daysOverdue']),
      outstandingFine: _asDouble(json['outstandingFine']),
      liveFinePreview: _asDouble(json['liveFinePreview']),
    );
  }

  final String id;
  final String issueNumber;
  final String status;
  final String dueDate;
  final String bookTitle;
  final String accessionNumber;
  final String barcodeValue;
  final String borrowerName;
  final String borrowerCode;
  final bool isOverdue;
  final int daysOverdue;
  final double outstandingFine;
  final double liveFinePreview;

  bool get isIssued => status == 'ISSUED';

  @override
  List<Object?> get props => [
        id,
        issueNumber,
        status,
        dueDate,
        bookTitle,
        accessionNumber,
        barcodeValue,
        borrowerName,
        borrowerCode,
        isOverdue,
        daysOverdue,
        outstandingFine,
        liveFinePreview,
      ];
}

class LibraryMemberItem extends Equatable {
  const LibraryMemberItem({
    required this.id,
    required this.name,
    required this.email,
    required this.userType,
    required this.memberCode,
    required this.classOrRole,
    this.activeLoansCount = 0,
    this.maxBooks = 0,
    this.unpaidFines = 0,
    this.canBorrow = true,
  });

  factory LibraryMemberItem.fromJson(Map<String, Object?> json) {
    return LibraryMemberItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      userType: (json['userType'] ?? 'STUDENT').toString(),
      memberCode: (json['memberCode'] ?? '').toString(),
      classOrRole: (json['classOrRole'] ?? '').toString(),
      activeLoansCount: _asInt(json['activeLoansCount']),
      maxBooks: _asInt(json['maxBooks']),
      unpaidFines: _asDouble(json['unpaidFines']),
      canBorrow: json['canBorrow'] != false,
    );
  }

  final String id;
  final String name;
  final String email;
  final String userType;
  final String memberCode;
  final String classOrRole;
  final int activeLoansCount;
  final int maxBooks;
  final double unpaidFines;
  final bool canBorrow;

  @override
  List<Object?> get props => [
        id,
        name,
        email,
        userType,
        memberCode,
        classOrRole,
        activeLoansCount,
        maxBooks,
        unpaidFines,
        canBorrow,
      ];
}

class LibraryReservationItem extends Equatable {
  const LibraryReservationItem({
    required this.id,
    required this.status,
    required this.bookTitle,
    required this.userName,
    required this.reservedDate,
  });

  factory LibraryReservationItem.fromJson(Map<String, Object?> json) {
    final book = _asMap(json['book']);
    final user = _asMap(json['user']);
    final fullName = '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}'.trim();
    final rawDate = (json['reservedAt'] ?? '').toString();
    return LibraryReservationItem(
      id: (json['id'] ?? '').toString(),
      status: (json['status'] ?? 'ACTIVE').toString(),
      bookTitle: (book['title'] ?? '').toString(),
      userName: fullName.isEmpty ? (user['email'] ?? '').toString() : fullName,
      reservedDate: rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate,
    );
  }

  final String id;
  final String status;
  final String bookTitle;
  final String userName;
  final String reservedDate;

  bool get isActive => status == 'ACTIVE' || status == 'READY';

  @override
  List<Object?> get props => [id, status, bookTitle, userName, reservedDate];
}

class LibraryScanResult extends Equatable {
  const LibraryScanResult({
    required this.matchType,
    required this.code,
    this.copy,
    this.book,
    this.activeLoan,
    this.member,
    this.existingBook,
  });

  factory LibraryScanResult.fromJson(Map<String, Object?> json) {
    final rawCopy = json['copy'];
    final rawBook = json['book'];
    final rawLoan = json['activeLoan'];
    final rawMember = json['member'];
    final rawExisting = json['existingBook'];
    return LibraryScanResult(
      matchType: (json['matchType'] ?? 'NOT_FOUND').toString(),
      code: (json['code'] ?? '').toString(),
      copy: rawCopy is Map<String, Object?> ? LibraryBookCopy.fromJson(rawCopy) : null,
      book: rawBook is Map<String, Object?> ? LibraryBookItem.fromJson(rawBook) : null,
      activeLoan: rawLoan is Map<String, Object?> ? LibraryLoanItem.fromJson(rawLoan) : null,
      member: rawMember is Map<String, Object?> ? LibraryMemberItem.fromJson(rawMember) : null,
      existingBook:
          rawExisting is Map<String, Object?> ? LibraryBookItem.fromJson(rawExisting) : null,
    );
  }

  final String matchType;
  final String code;
  final LibraryBookCopy? copy;
  final LibraryBookItem? book;
  final LibraryLoanItem? activeLoan;
  final LibraryMemberItem? member;
  final LibraryBookItem? existingBook;

  @override
  List<Object?> get props => [matchType, code, copy, book, activeLoan, member, existingBook];
}

class LibraryIsbnLookupResult extends Equatable {
  const LibraryIsbnLookupResult({
    this.found = false,
    this.title = '',
    this.authors = '',
    this.publisher = '',
    this.category = 'TEXTBOOK',
    this.isbn13 = '',
    this.isbn10 = '',
  });

  factory LibraryIsbnLookupResult.fromJson(Map<String, Object?> json) {
    final meta = json['book'] is Map<String, Object?>
        ? json['book'] as Map<String, Object?>
        : json;
    return LibraryIsbnLookupResult(
      found: json['found'] != false && (meta['title'] ?? '').toString().isNotEmpty,
      title: (meta['title'] ?? '').toString(),
      authors: (meta['authors'] ?? '').toString(),
      publisher: (meta['publisher'] ?? '').toString(),
      category: (meta['suggestedCategory'] ?? meta['category'] ?? 'TEXTBOOK').toString(),
      isbn13: (meta['isbn13'] ?? json['isbn13'] ?? '').toString(),
      isbn10: (meta['isbn10'] ?? json['isbn10'] ?? '').toString(),
    );
  }

  final bool found;
  final String title;
  final String authors;
  final String publisher;
  final String category;
  final String isbn13;
  final String isbn10;

  @override
  List<Object?> get props => [found, title, authors, publisher, category, isbn13, isbn10];
}

List<LibraryOptionItem> _optionsList(Object? raw) => <LibraryOptionItem>[
      if (raw is List)
        for (final item in raw)
          if (item is Map<String, Object?>) LibraryOptionItem.fromJson(item),
    ];

Map<String, Object?> _asMap(Object? value) =>
    value is Map<String, Object?> ? value : const <String, Object?>{};

int _asInt(Object? value, {int fallback = 0}) =>
    value is num ? value.toInt() : int.tryParse('${value ?? ''}') ?? fallback;

double _asDouble(Object? value, {double fallback = 0}) =>
    value is num ? value.toDouble() : double.tryParse('${value ?? ''}') ?? fallback;
