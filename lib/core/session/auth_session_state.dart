import 'package:equatable/equatable.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/core/theme/school_theme.dart';
import 'package:school_erp_app/features/auth/data/user_profile.dart';

/// `unknown` only while the saved session is being read at launch (splash screen).
enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthSessionState extends Equatable {
  const AuthSessionState.unknown()
      : status = AuthStatus.unknown,
        session = null,
        profile = null,
        notice = null,
        schoolCode = '',
        schoolTheme = null;

  /// [notice] is a message for the sign-in screen, for example "session expired".
  const AuthSessionState.unauthenticated({
    this.notice,
    this.schoolCode = '',
    this.schoolTheme,
  })  : status = AuthStatus.unauthenticated,
        session = null,
        profile = null;

  const AuthSessionState.authenticated(
    Session this.session,
    UserProfile this.profile, {
    String? schoolCode,
    this.schoolTheme,
  })  : status = AuthStatus.authenticated,
        notice = null,
        schoolCode = schoolCode ?? '';

  final AuthStatus status;
  final Session? session;
  final UserProfile? profile;
  final String? notice;
  final String schoolCode;
  final SchoolThemeColors? schoolTheme;

  bool get hasSchoolCode => schoolCode.trim().isNotEmpty;

  SchoolThemeColors? get activeSchoolTheme => profile?.schoolTheme ?? schoolTheme;

  @override
  List<Object?> get props => [status, session, profile, notice, schoolCode, schoolTheme];
}
