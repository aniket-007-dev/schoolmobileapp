import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/payroll/data/payroll_models.dart';

/// Self-service payroll API calls (`/api/v1/payroll/me*`).
/// Strictly scoped by the backend to the signed-in employee only.
class PayrollRepository {
  PayrollRepository(this._api);

  final ApiClient _api;

  Future<MyPayrollData> fetchMyPayroll(Session session, String period) async {
    final data = await _api.get(
      'payroll/me',
      queryParameters: {'period': period},
      session: session,
    );
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    return MyPayrollData.fromJson(data);
  }

  Future<void> requestAdvance(
    Session session, {
    required String period,
    required double amount,
    required double installment,
    required String reason,
  }) async {
    await _api.post(
      'payroll/me/advances',
      body: {
        'period': period,
        'amount': amount,
        'installment': installment,
        'reason': reason.trim(),
      },
      session: session,
    );
  }

  Future<({String name, int sizeBytes})> fetchMyDocument(Session session, String id) async {
    final data = await _api.get('payroll/me/documents/$id', session: session);
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    final name = data['name']?.toString() ?? 'Document.pdf';
    final content = data['content']?.toString() ?? '';
    return (name: name, sizeBytes: (content.length * 3) ~/ 4);
  }
}
