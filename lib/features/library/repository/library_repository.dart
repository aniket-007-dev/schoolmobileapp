import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/library/data/library_models.dart';

class LibraryRepository {
  LibraryRepository(this._api);

  final ApiClient _api;

  Future<LibraryOptionsData> fetchOptions(Session session) async {
    final data = await _api.get('library/options', session: session);
    return LibraryOptionsData.fromJson(_asMap(data));
  }

  Future<LibraryIsbnLookupResult> lookupIsbn(Session session, String isbn) async {
    final clean = isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
    final data = await _api.get('library/isbn/$clean', session: session);
    return LibraryIsbnLookupResult.fromJson(_asMap(data));
  }

  Future<LibraryScanResult> scanLookup(Session session, String code) async {
    final data = await _api.get(
      'library/scan',
      queryParameters: {'code': code.trim()},
      session: session,
    );
    return LibraryScanResult.fromJson(_asMap(data));
  }

  Future<List<LibraryBookItem>> fetchBooks(
    Session session, {
    String? search,
    String? category,
    String? availability,
    int page = 1,
    int limit = 30,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (category != null && category.isNotEmpty && category != 'ALL') 'category': category,
      if (availability != null && availability.isNotEmpty && availability != 'ALL')
        'availability': availability,
    };
    final data = await _api.get('library/books', queryParameters: query, session: session);
    final raw = _asMap(data)['items'];
    return <LibraryBookItem>[
      if (raw is List)
        for (final row in raw)
          if (row is Map<String, Object?>) LibraryBookItem.fromJson(row),
    ];
  }

  Future<void> createBook(Session session, Map<String, Object?> payload) async {
    await _api.post('library/books', session: session, body: payload);
  }

  Future<void> addCopies(
    Session session,
    String bookId, {
    required int quantity,
    String condition = 'GOOD',
    String? rackLocation,
  }) async {
    await _api.post(
      'library/books/$bookId/copies',
      session: session,
      body: {
        'quantity': quantity,
        'condition': condition,
        if (rackLocation != null && rackLocation.trim().isNotEmpty)
          'rackLocation': rackLocation.trim(),
      },
    );
  }

  Future<List<LibraryLoanItem>> fetchLoans(
    Session session, {
    String status = 'ALL',
    String? search,
    int page = 1,
    int limit = 30,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'limit': '$limit',
      'status': status,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final data = await _api.get('library/loans', queryParameters: query, session: session);
    final raw = _asMap(data)['items'];
    return <LibraryLoanItem>[
      if (raw is List)
        for (final row in raw)
          if (row is Map<String, Object?>) LibraryLoanItem.fromJson(row),
    ];
  }

  Future<void> issueBook(
    Session session, {
    required String barcodeOrCopyId,
    required String borrowerCodeOrId,
    bool byId = false,
  }) async {
    await _api.post(
      'library/loans/issue',
      session: session,
      body: byId
          ? {'copyId': barcodeOrCopyId, 'borrowerUserId': borrowerCodeOrId}
          : {'barcode': barcodeOrCopyId.trim(), 'borrowerCode': borrowerCodeOrId.trim()},
    );
  }

  Future<void> returnBook(
    Session session, {
    String? loanId,
    String? barcode,
    String? condition,
    double finePaidAmount = 0,
    double fineWaivedAmount = 0,
    String? finePaymentMode,
  }) async {
    await _api.post(
      'library/loans/return',
      session: session,
      body: {
        if (loanId != null && loanId.isNotEmpty) 'loanId': loanId,
        if (barcode != null && barcode.trim().isNotEmpty) 'barcode': barcode.trim(),
        if (condition != null && condition.isNotEmpty) 'condition': condition,
        'finePaidAmount': finePaidAmount,
        'fineWaivedAmount': fineWaivedAmount,
        if (finePaymentMode != null && finePaymentMode.isNotEmpty)
          'finePaymentMode': finePaymentMode,
      },
    );
  }

  Future<void> renewBook(Session session, String loanId, {int? extraDays}) async {
    await _api.post(
      'library/loans/$loanId/renew',
      session: session,
      body: {'extraDays': ?extraDays},
    );
  }

  Future<void> settleFine(
    Session session,
    String loanId, {
    double paidAmount = 0,
    double waivedAmount = 0,
    String paymentMode = 'CASH',
  }) async {
    await _api.post(
      'library/loans/$loanId/fine-settle',
      session: session,
      body: {
        'paidAmount': paidAmount,
        'waivedAmount': waivedAmount,
        'paymentMode': paymentMode,
      },
    );
  }

  Future<List<LibraryMemberItem>> fetchMembers(
    Session session, {
    String userType = 'ALL',
    String? search,
    int page = 1,
    int limit = 30,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'limit': '$limit',
      'userType': userType,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
    };
    final data = await _api.get('library/members', queryParameters: query, session: session);
    final raw = _asMap(data)['items'];
    return <LibraryMemberItem>[
      if (raw is List)
        for (final row in raw)
          if (row is Map<String, Object?>) LibraryMemberItem.fromJson(row),
    ];
  }

  Future<List<LibraryReservationItem>> fetchReservations(
    Session session, {
    String status = 'ALL',
  }) async {
    final data = await _api.get(
      'library/reservations',
      queryParameters: {if (status != 'ALL') 'status': status},
      session: session,
    );
    final raw = _asMap(data)['items'];
    return <LibraryReservationItem>[
      if (raw is List)
        for (final row in raw)
          if (row is Map<String, Object?>) LibraryReservationItem.fromJson(row),
    ];
  }

  Future<void> createReservation(
    Session session, {
    required String bookId,
    required String userId,
  }) async {
    await _api.post(
      'library/reservations',
      session: session,
      body: {'bookId': bookId, 'userId': userId},
    );
  }

  Future<void> cancelReservation(Session session, String reservationId) async {
    await _api.post('library/reservations/$reservationId/cancel', session: session);
  }

  Future<void> updateSettings(Session session, Map<String, Object?> payload) async {
    await _api.put('library/settings', session: session, body: payload);
  }

  static Map<String, Object?> _asMap(Object? value) =>
      value is Map<String, Object?> ? value : const <String, Object?>{};
}
