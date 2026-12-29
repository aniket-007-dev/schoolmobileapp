import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/standards/data/standard_models.dart';

class StandardsRepository {
  StandardsRepository(this._api);

  final ApiClient _api;

  Future<StandardsSummary> fetchSummary(Session session) async {
    final data = await _api.get('standards/summary', session: session);
    return StandardsSummary.fromJson(_asMap(data));
  }

  Future<({List<StandardDomainGroup> domains, Map<String, Object?> meta})> fetchDomains(
    Session session, {
    String? subjectId,
    String? search,
    String? source,
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (subjectId != null && subjectId.isNotEmpty) 'subjectId': subjectId,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (source != null && source.isNotEmpty) 'source': source,
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final res = await _api.getWithMeta(
      'standards/domains',
      queryParameters: query,
      session: session,
    );
    final list = <StandardDomainGroup>[
      if (res.data is List)
        for (final row in res.data as List<Object?>)
          if (row is Map<String, Object?>) StandardDomainGroup.fromJson(row),
    ];
    return (domains: list, meta: res.meta);
  }

  Future<List<CompetencyStandardItem>> fetchStandards(
    Session session, {
    required String subjectId,
    required String domainKey,
    String? search,
    String? source,
    String? status,
    int page = 1,
    int limit = 50,
  }) async {
    final query = <String, String>{
      'subjectId': subjectId,
      'domainKey': domainKey,
      'page': '$page',
      'limit': '$limit',
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (source != null && source.isNotEmpty) 'source': source,
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final data = await _api.get('standards', queryParameters: query, session: session);
    return <CompetencyStandardItem>[
      if (data is List)
        for (final row in data)
          if (row is Map<String, Object?>) CompetencyStandardItem.fromJson(row),
    ];
  }

  Future<CompetencyStandardItem> createStandard(
    Session session, {
    required String subjectId,
    required String domain,
    required String code,
    required String title,
    required String description,
    String? framework,
    bool isActive = true,
  }) async {
    final data = await _api.post(
      'standards',
      session: session,
      body: {
        'subjectId': subjectId,
        'domain': domain.trim(),
        'code': code.trim().toUpperCase(),
        'title': title.trim(),
        'description': description.trim(),
        'framework': (framework == null || framework.trim().isEmpty) ? null : framework.trim(),
        'isActive': isActive,
      },
    );
    return CompetencyStandardItem.fromJson(_asMap(data));
  }

  Future<CompetencyStandardItem> updateStandard(
    Session session, {
    required String id,
    required int revision,
    required String subjectId,
    required String domain,
    required String code,
    required String title,
    required String description,
    String? framework,
    required bool isActive,
  }) async {
    final data = await _api.patch(
      'standards/$id',
      session: session,
      body: {
        'subjectId': subjectId,
        'domain': domain.trim(),
        'code': code.trim().toUpperCase(),
        'title': title.trim(),
        'description': description.trim(),
        'framework': (framework == null || framework.trim().isEmpty) ? null : framework.trim(),
        'isActive': isActive,
        'revision': revision,
      },
    );
    return CompetencyStandardItem.fromJson(_asMap(data));
  }

  Future<void> deleteStandard(Session session, String id, int revision) async {
    await _api.delete(
      'standards/$id',
      session: session,
      body: {'revision': revision},
    );
  }

  static Map<String, Object?> _asMap(Object? value) =>
      value is Map<String, Object?> ? value : const <String, Object?>{};
}
