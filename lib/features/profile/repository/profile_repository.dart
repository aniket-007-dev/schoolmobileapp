import 'package:school_erp_app/core/network/api_client.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/profile/data/my_profile_models.dart';

/// The signed-in user's own profile. The backend reads the user from the session token.
class ProfileRepository {
  ProfileRepository(this._api);

  final ApiClient _api;

  Future<MyProfile> fetchMyProfile(Session session) async {
    final data = await _api.get('profile/me', session: session);
    return MyProfile.fromJson(_asMap(data));
  }

  /// Sends only the [changes] (field key -> new value; an empty string clears the field) and
  /// returns the saved profile.
  Future<MyProfile> updateMyProfile(Session session, Map<String, String> changes) async {
    final data = await _api.patch('profile/me', session: session, body: changes);
    return MyProfile.fromJson(_asMap(data));
  }

  static Map<String, Object?> _asMap(Object? value) =>
      value is Map<String, Object?> ? value : const <String, Object?>{};
}
