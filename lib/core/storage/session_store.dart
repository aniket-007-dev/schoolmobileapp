import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/theme/school_theme.dart';

/// Where the signed-in session, school code, and school theme are kept between app launches.
abstract class SessionStore {
  Future<Session?> read();
  Future<void> write(Session session);
  Future<void> clear();

  Future<String?> readSchoolCode();
  Future<void> writeSchoolCode(String schoolCode);
  Future<void> clearSchoolCode();

  Future<SchoolThemeColors?> readSchoolTheme() async => null;
  Future<void> writeSchoolTheme(SchoolThemeColors theme) async {}
  Future<void> clearSchoolTheme() async {}
}

/// Production store: the device's encrypted storage (Keychain / Keystore).
class SecureSessionStore implements SessionStore {
  SecureSessionStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _accessKey = 'educript_access_token';
  static const _refreshKey = 'educript_refresh_token';
  static const _schoolCodeKey = 'educript_school_code';
  static const _schoolThemeKey = 'educript_school_theme';

  final FlutterSecureStorage _storage;

  @override
  Future<Session?> read() async {
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    if (access == null || refresh == null) return null;
    return Session(accessToken: access, refreshToken: refresh);
  }

  @override
  Future<void> write(Session session) async {
    await _storage.write(key: _accessKey, value: session.accessToken);
    await _storage.write(key: _refreshKey, value: session.refreshToken);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }

  @override
  Future<String?> readSchoolCode() => _storage.read(key: _schoolCodeKey);

  @override
  Future<void> writeSchoolCode(String schoolCode) =>
      _storage.write(key: _schoolCodeKey, value: schoolCode.trim().toUpperCase());

  @override
  Future<void> clearSchoolCode() => _storage.delete(key: _schoolCodeKey);

  @override
  Future<SchoolThemeColors?> readSchoolTheme() async {
    final raw = await _storage.read(key: _schoolThemeKey);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        return SchoolThemeColors.fromJson(decoded);
      }
      if (decoded is Map) {
        return SchoolThemeColors.fromJson(decoded.map((k, v) => MapEntry(k.toString(), v)));
      }
    } catch (_) {
      // Ignore malformed cached theme JSON.
    }
    return null;
  }

  @override
  Future<void> writeSchoolTheme(SchoolThemeColors theme) =>
      _storage.write(key: _schoolThemeKey, value: jsonEncode(theme.toJson()));

  @override
  Future<void> clearSchoolTheme() => _storage.delete(key: _schoolThemeKey);
}

/// For tests: keeps the session, school code, and school theme in memory only.
class MemorySessionStore implements SessionStore {
  MemorySessionStore({String? initialSchoolCode, SchoolThemeColors? initialSchoolTheme})
      : _schoolCode = initialSchoolCode,
        _schoolTheme = initialSchoolTheme;

  Session? _session;
  String? _schoolCode;
  SchoolThemeColors? _schoolTheme;

  @override
  Future<Session?> read() async => _session;

  @override
  Future<void> write(Session session) async => _session = session;

  @override
  Future<void> clear() async => _session = null;

  @override
  Future<String?> readSchoolCode() async => _schoolCode;

  @override
  Future<void> writeSchoolCode(String schoolCode) async =>
      _schoolCode = schoolCode.trim().toUpperCase();

  @override
  Future<void> clearSchoolCode() async => _schoolCode = null;

  @override
  Future<SchoolThemeColors?> readSchoolTheme() async => _schoolTheme;

  @override
  Future<void> writeSchoolTheme(SchoolThemeColors theme) async => _schoolTheme = theme;

  @override
  Future<void> clearSchoolTheme() async => _schoolTheme = null;
}
