import 'dart:math';

import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/certificates/data/certificate_models.dart';

class CertificatesRepository {
  CertificatesRepository(this._api);

  final ApiClient _api;
  static final Random _rng = Random();

  static String newOperationId() {
    final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20, 32)}';
  }

  Future<CertificateOptionsData> fetchOptions(Session session) async {
    final data = await _api.get('certificates/options', session: session);
    return CertificateOptionsData.fromJson(_asMap(data));
  }

  Future<({List<CertificateItem> rows, CertificateSummary summary})> fetchCertificates(
    Session session, {
    String? search,
    String? type,
    String? status,
    String? recipientType,
    int page = 1,
    int limit = 25,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (type != null && type.isNotEmpty) 'type': type,
      if (status != null && status.isNotEmpty && status != 'ALL') 'status': status,
      if (recipientType != null && recipientType.isNotEmpty) 'recipientType': recipientType,
    };
    final data = await _api.get('certificates', queryParameters: query, session: session);
    final map = _asMap(data);
    final rawRows = map['rows'];
    final rows = <CertificateItem>[
      if (rawRows is List)
        for (final row in rawRows)
          if (row is Map<String, Object?>) CertificateItem.fromJson(row),
    ];
    final summary = CertificateSummary.fromJson(_asMap(map['summary']));
    return (rows: rows, summary: summary);
  }

  Future<List<CertificateRequestItem>> fetchRequests(
    Session session, {
    String? search,
    String? type,
    String status = 'PENDING',
    int page = 1,
    int limit = 25,
  }) async {
    final query = <String, String>{
      'status': status,
      'page': '$page',
      'limit': '$limit',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (type != null && type.isNotEmpty) 'type': type,
    };
    final data = await _api.get('certificates/requests', queryParameters: query, session: session);
    return <CertificateRequestItem>[
      if (data is List)
        for (final row in data)
          if (row is Map<String, Object?>) CertificateRequestItem.fromJson(row),
    ];
  }

  Future<List<CertificateRecipientItem>> fetchRecipients(
    Session session, {
    required String recipientType,
    String? search,
    String? classId,
    int limit = 30,
  }) async {
    final query = <String, String>{
      'recipientType': recipientType,
      'limit': '$limit',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (classId != null && classId.isNotEmpty) 'classId': classId,
    };
    final data = await _api.get('certificates/recipients', queryParameters: query, session: session);
    return <CertificateRecipientItem>[
      if (data is List)
        for (final row in data)
          if (row is Map<String, Object?>) CertificateRecipientItem.fromJson(row),
    ];
  }

  Future<CertificateDocumentData> fetchDocument(Session session, String id) async {
    final data = await _api.get('certificates/$id', session: session);
    return CertificateDocumentData.fromJson(_asMap(data));
  }

  Future<CertificateDocumentData> previewDraft(
    Session session,
    Map<String, Object?> payload,
  ) async {
    final data = await _api.post('certificates/preview', session: session, body: payload);
    return CertificateDocumentData.fromJson(_asMap(data));
  }

  Future<void> generate(Session session, Map<String, Object?> payload) async {
    await _api.post('certificates', session: session, body: payload);
  }

  Future<void> editDraft(
    Session session,
    String id, {
    required String templateBody,
    String? customTitle,
    required int revision,
  }) async {
    await _api.patch(
      'certificates/$id',
      session: session,
      body: {
        'templateBody': templateBody,
        if (customTitle != null && customTitle.trim().isNotEmpty) 'customTitle': customTitle.trim(),
        'revision': revision,
      },
    );
  }

  Future<void> issueCertificate(Session session, String id) async {
    await _api.post('certificates/$id/issue', session: session);
  }

  Future<void> sendCertificate(Session session, String id) async {
    await _api.post('certificates/$id/send', session: session);
  }

  Future<void> duplicateCertificate(Session session, String id) async {
    await _api.post(
      'certificates/$id/duplicate',
      session: session,
      body: {'operationId': newOperationId()},
    );
  }

  Future<void> deleteCertificate(Session session, String id) async {
    await _api.delete('certificates/$id', session: session);
  }

  Future<void> approveRequest(
    Session session,
    String id, {
    required String documentDate,
    String? purpose,
  }) async {
    await _api.post(
      'certificates/requests/$id/approve',
      session: session,
      body: {
        'documentDate': documentDate,
        if (purpose != null && purpose.trim().isNotEmpty) 'purpose': purpose.trim(),
      },
    );
  }

  Future<void> rejectRequest(Session session, String id, String note) async {
    await _api.post(
      'certificates/requests/$id/reject',
      session: session,
      body: {'note': note.trim()},
    );
  }

  static Map<String, Object?> _asMap(Object? value) =>
      value is Map<String, Object?> ? value : const <String, Object?>{};
}
