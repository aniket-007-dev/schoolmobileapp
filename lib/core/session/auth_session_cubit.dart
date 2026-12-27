import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_state.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/theme/school_theme.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';
import 'package:school_erp_app/features/auth/repository/auth_repository.dart';

/// App-wide sign-in state. The router listens to it (app/router.dart).
class AuthSessionCubit extends Cubit<AuthSessionState> {
  AuthSessionCubit(this._auth) : super(const AuthSessionState.unknown());

  final AuthRepository _auth;

  Session? get session => state.session;

  /// Runs once at launch: reads saved school code, school theme & session and decides which screen to show.
  Future<void> restore() async {
    final savedCode = await _safeReadSchoolCode();
    final savedTheme = await _safeReadSchoolTheme();
    final saved = await _auth.restoreSession();
    if (saved == null) {
      emit(AuthSessionState.unauthenticated(schoolCode: savedCode, schoolTheme: savedTheme));
      return;
    }
    final resolvedCode = savedCode.isNotEmpty
        ? savedCode
        : saved.profile.schoolCode.trim().toUpperCase();
    if (savedCode.isEmpty && resolvedCode.isNotEmpty) {
      await _auth.saveSchoolCode(resolvedCode);
    }
    final resolvedTheme = saved.profile.schoolTheme ?? savedTheme;
    emit(
      AuthSessionState.authenticated(
        saved.session,
        saved.profile,
        schoolCode: resolvedCode,
        schoolTheme: resolvedTheme,
      ),
    );
  }

  Future<void> saveSchoolCode(String schoolCode) async {
    final clean = schoolCode.trim().toUpperCase();
    if (clean.isEmpty) return;
    final previousCode = state.schoolCode;
    await _auth.saveSchoolCode(clean);
    emit(
      AuthSessionState.unauthenticated(
        notice: state.notice,
        schoolCode: clean,
        schoolTheme: previousCode == clean ? state.schoolTheme : null,
      ),
    );
  }

  Future<void> resetSchoolCode() async {
    await _auth.clearSchoolCode();
    emit(const AuthSessionState.unauthenticated(schoolCode: '', schoolTheme: null));
  }

  void signedIn(Session session, UserProfile profile) {
    final resolvedCode = profile.schoolCode.trim().isNotEmpty
        ? profile.schoolCode.trim().toUpperCase()
        : state.schoolCode;
    emit(
      AuthSessionState.authenticated(
        session,
        profile,
        schoolCode: resolvedCode,
        schoolTheme: profile.schoolTheme ?? state.schoolTheme,
      ),
    );
  }

  /// Reloads `/auth/me` so role, permission, designation, location and school color updates appear at once.
  Future<String?> refreshProfile() async {
    final current = state.session;
    if (current == null) return null;
    try {
      final profile = await _auth.loadProfile(current);
      final resolvedCode = state.schoolCode.isNotEmpty
          ? state.schoolCode
          : profile.schoolCode.trim().toUpperCase();
      emit(
        AuthSessionState.authenticated(
          current,
          profile,
          schoolCode: resolvedCode,
          schoolTheme: profile.schoolTheme ?? state.schoolTheme,
        ),
      );
      return null;
    } on ApiException catch (error) {
      if (error.kind == ApiErrorKind.unauthorized || error.kind == ApiErrorKind.rejected) {
        await expire();
      }
      return error.message;
    }
  }

  Future<void> signOut() async {
    final current = state.session;
    final savedCode = state.schoolCode;
    final savedTheme = state.activeSchoolTheme;
    if (current != null) await _auth.logout(current);
    emit(AuthSessionState.unauthenticated(schoolCode: savedCode, schoolTheme: savedTheme));
  }

  /// Called by ApiClient on a 401.
  Future<void> expire() async {
    if (state.status != AuthStatus.authenticated) return;
    final savedCode = state.schoolCode;
    final savedTheme = state.activeSchoolTheme;
    await _auth.clearSession();
    emit(
      AuthSessionState.unauthenticated(
        notice: ApiException.sessionExpiredMessage,
        schoolCode: savedCode,
        schoolTheme: savedTheme,
      ),
    );
  }

  Future<String> _safeReadSchoolCode() async {
    try {
      return await _auth.readSavedSchoolCode();
    } catch (_) {
      return '';
    }
  }

  Future<SchoolThemeColors?> _safeReadSchoolTheme() async {
    try {
      return await _auth.readSavedSchoolTheme();
    } catch (_) {
      return null;
    }
  }
}
