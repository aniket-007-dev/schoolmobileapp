import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/storage/session_store.dart';
import 'package:school_erp_app/core/theme/school_theme.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';

/// A signed-in session together with the person it belongs to.
typedef SignedInUser = ({Session session, UserProfile profile});

/// Sign in, sign out and restore the saved session. All backend auth calls live here.
class AuthRepository {
  AuthRepository(this._api, this._store);

  final ApiClient _api;
  final SessionStore _store;

  /// `POST /auth/login`, then `GET /auth/me`. The session is saved only after both succeed.
  Future<SignedInUser> login({
    required String email,
    required String password,
    String? schoolCode,
  }) async {
    final trimmedCode = (schoolCode ?? '').trim().toUpperCase();
    final data = await _api.post(
      'auth/login',
      body: {
        'email': email.trim(),
        'password': password,
        if (trimmedCode.isNotEmpty) 'schoolCode': trimmedCode,
        'deviceName': 'Educript mobile app',
      },
    );
    final session = _sessionFrom(data);
    final profile = await loadProfile(session);
    await _store.write(session);
    final resolvedCode = trimmedCode.isNotEmpty ? trimmedCode : profile.schoolCode.trim().toUpperCase();
    if (resolvedCode.isNotEmpty) {
      await _store.writeSchoolCode(resolvedCode);
    }
    if (profile.schoolTheme != null) {
      await _store.writeSchoolTheme(profile.schoolTheme!);
    }
    return (session: session, profile: profile);
  }

  Future<String> readSavedSchoolCode() async => (await _store.readSchoolCode() ?? '').trim().toUpperCase();

  Future<void> saveSchoolCode(String schoolCode) => _store.writeSchoolCode(schoolCode);

  Future<void> clearSchoolCode() async {
    await _store.clearSchoolCode();
    await _store.clearSchoolTheme();
  }

  Future<SchoolThemeColors?> readSavedSchoolTheme() => _store.readSchoolTheme();

  Future<void> saveSchoolTheme(SchoolThemeColors theme) => _store.writeSchoolTheme(theme);

  /// `GET /auth/me`.
  Future<UserProfile> loadProfile(Session session) async {
    final data = await _api.get('auth/me', session: session);
    if (data is! Map<String, Object?>) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    final profile = UserProfile.fromJson(data);
    if (profile.schoolTheme != null) {
      await _store.writeSchoolTheme(profile.schoolTheme!);
    }
    return profile;
  }

  /// The saved session if it still works, otherwise null (and it is cleared when the server
  /// rejects it). When the server cannot be reached the session is kept for the next launch.
  Future<SignedInUser?> restoreSession() async {
    final saved = await _store.read();
    if (saved == null) return null;
    try {
      return (session: saved, profile: await loadProfile(saved));
    } on ApiException catch (error) {
      final rejected =
          error.kind == ApiErrorKind.unauthorized || error.kind == ApiErrorKind.rejected;
      if (rejected) await _store.clear();
      return null;
    }
  }

  /// `POST /auth/logout`. The session is cleared even if the server cannot be reached.
  Future<void> logout(Session session) async {
    try {
      await _api.post('auth/logout', session: session);
    } on ApiException {
      // Signing out must always work on the device.
    }
    await _store.clear();
  }

  Future<void> clearSession() => _store.clear();

  static Session _sessionFrom(Object? data) {
    final map = data is Map<String, Object?> ? data : const <String, Object?>{};
    final access = map['accessToken']?.toString() ?? '';
    final refresh = map['refreshToken']?.toString() ?? '';
    if (access.isEmpty) {
      throw const ApiException(ApiException.serverMessage, kind: ApiErrorKind.server);
    }
    return Session(accessToken: access, refreshToken: refresh);
  }
}
