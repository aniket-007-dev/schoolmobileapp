import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/profile/data/my_profile_models.dart';
import 'package:school_erp_app/features/profile/repository/profile_repository.dart';

class MyProfileState extends Equatable {
  const MyProfileState({
    this.loading = false,
    this.saving = false,
    this.profile,
    this.error = '',
    this.saveError = '',
    this.savedAt = 0,
  });

  final bool loading;
  final bool saving;
  final MyProfile? profile;

  /// Why the profile could not be loaded.
  final String error;

  /// Why the last save failed; shown at the top of the edit form.
  final String saveError;

  /// Changes after every successful save, so the screen can react once.
  final int savedAt;

  MyProfileState copyWith({
    bool? loading,
    bool? saving,
    MyProfile? profile,
    String? error,
    String? saveError,
    int? savedAt,
  }) =>
      MyProfileState(
        loading: loading ?? this.loading,
        saving: saving ?? this.saving,
        profile: profile ?? this.profile,
        error: error ?? this.error,
        saveError: saveError ?? this.saveError,
        savedAt: savedAt ?? this.savedAt,
      );

  @override
  List<Object?> get props => [loading, saving, profile, error, saveError, savedAt];
}

class MyProfileCubit extends Cubit<MyProfileState> {
  MyProfileCubit(this._repository, this._session) : super(const MyProfileState(loading: true));

  final ProfileRepository _repository;
  final Session _session;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: ''));
    try {
      final profile = await _repository.fetchMyProfile(_session);
      if (!isClosed) emit(state.copyWith(loading: false, profile: profile));
    } on ApiException catch (error) {
      if (!isClosed) emit(state.copyWith(loading: false, error: error.message));
    }
  }

  /// Saves only the fields whose value differs from the loaded profile. Returns true when
  /// the save succeeded or there was nothing to save.
  Future<bool> save(Map<String, String> values) async {
    final profile = state.profile;
    if (profile == null || state.saving) return false;
    final changes = {
      for (final entry in values.entries)
        if (profile.canEdit(entry.key) && entry.value.trim() != profile.valueOf(entry.key))
          entry.key: entry.value.trim(),
    };
    if (changes.isEmpty) return true;

    emit(state.copyWith(saving: true, saveError: ''));
    try {
      final saved = await _repository.updateMyProfile(_session, changes);
      if (!isClosed) {
        emit(state.copyWith(saving: false, profile: saved, savedAt: state.savedAt + 1));
      }
      return true;
    } on ApiException catch (error) {
      if (!isClosed) emit(state.copyWith(saving: false, saveError: error.message));
      return false;
    }
  }

  void clearSaveError() => emit(state.copyWith(saveError: ''));
}
