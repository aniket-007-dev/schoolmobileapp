import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/expenses/data/expense_models.dart';

/// Self-service Expense Claims API calls (`schoolerpbackend/src/modules/expenses/`).
/// Always requests `scope=MINE` so teachers and non-teaching staff only view their own claims.
class ExpenseRepository {
  ExpenseRepository(this._api);

  final ApiClient _api;

  Future<ExpenseOptionsData> fetchOptions(Session session) async {
    final data = await _api.get('expenses/options', session: session);
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    return ExpenseOptionsData.fromJson(data);
  }

  Future<ExpenseClaimsPageData> fetchMyClaims(
    Session session, {
    String status = 'ALL',
    String category = 'ALL',
    String search = '',
    int limit = 50,
  }) async {
    final trimmedSearch = search.trim();
    final data = await _api.get(
      'expenses',
      queryParameters: {
        'scope': 'MINE',
        'status': status,
        'category': category,
        'limit': '$limit',
        if (trimmedSearch.isNotEmpty) 'search': trimmedSearch,
      },
      session: session,
    );
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    return ExpenseClaimsPageData.fromJson(data);
  }

  Future<ExpenseClaimRecord> createClaim(
    Session session, {
    required String title,
    required String category,
    required String expenseDate,
    required double amount,
    required String paymentMode,
    required String description,
    String? locationId,
    String? merchantName,
    String? receiptNumber,
    String? receiptUrl,
    bool submitNow = false,
  }) async {
    final data = await _api.post(
      'expenses',
      body: {
        'title': title.trim(),
        'category': category,
        'expenseDate': expenseDate,
        'amount': amount,
        'paymentMode': paymentMode,
        'description': description.trim(),
        if (locationId != null && locationId.isNotEmpty) 'locationId': locationId,
        if (merchantName != null && merchantName.trim().isNotEmpty)
          'merchantName': merchantName.trim(),
        if (receiptNumber != null && receiptNumber.trim().isNotEmpty)
          'receiptNumber': receiptNumber.trim(),
        if (receiptUrl != null && receiptUrl.trim().isNotEmpty) 'receiptUrl': receiptUrl.trim(),
        'submitNow': submitNow,
      },
      session: session,
    );
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    return ExpenseClaimRecord.fromJson(data);
  }

  Future<ExpenseClaimRecord> updateClaim(
    Session session,
    String claimId, {
    required String title,
    required String category,
    required String expenseDate,
    required double amount,
    required String paymentMode,
    required String description,
    String? locationId,
    String? merchantName,
    String? receiptNumber,
    String? receiptUrl,
    bool submitNow = false,
  }) async {
    final data = await _api.patch(
      'expenses/$claimId',
      body: {
        'title': title.trim(),
        'category': category,
        'expenseDate': expenseDate,
        'amount': amount,
        'paymentMode': paymentMode,
        'description': description.trim(),
        if (locationId != null && locationId.isNotEmpty) 'locationId': locationId,
        'merchantName': (merchantName ?? '').trim().isEmpty ? null : merchantName!.trim(),
        'receiptNumber': (receiptNumber ?? '').trim().isEmpty ? null : receiptNumber!.trim(),
        'receiptUrl': (receiptUrl ?? '').trim().isEmpty ? null : receiptUrl!.trim(),
        'submitNow': submitNow,
      },
      session: session,
    );
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    return ExpenseClaimRecord.fromJson(data);
  }

  Future<ExpenseClaimRecord> submitClaim(Session session, String claimId) async {
    final data = await _api.post('expenses/$claimId/submit', session: session);
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    return ExpenseClaimRecord.fromJson(data);
  }

  Future<void> deleteClaim(Session session, String claimId) async {
    await _api.delete('expenses/$claimId', session: session);
  }
}
