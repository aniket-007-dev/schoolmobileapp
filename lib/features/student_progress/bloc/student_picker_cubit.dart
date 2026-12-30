import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';
import 'package:school_erp_app/features/student_progress/repository/student_progress_repository.dart';

class StudentPickerState extends Equatable {
  const StudentPickerState({
    this.loading = false,
    this.loadingMore = false,
    this.students = const [],
    this.hasMore = false,
    this.search = '',
    this.error = '',
  });

  final bool loading;
  final bool loadingMore;
  final List<StudentListItem> students;
  final bool hasMore;
  final String search;
  final String error;

  @override
  List<Object?> get props => [loading, loadingMore, students, hasMore, search, error];
}

/// Searches the students a staff member may see. Typing waits briefly before searching, and
/// an older search that finishes late is ignored, so results always match the box.
class StudentPickerCubit extends Cubit<StudentPickerState> {
  StudentPickerCubit(this._repository, this._session) : super(const StudentPickerState(loading: true));

  final StudentProgressRepository _repository;
  final Session _session;
  Timer? _debounce;
  int _page = 1;
  int _request = 0;

  Future<void> load() => _fetch(page: 1);

  void searchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!isClosed) _fetch(page: 1, search: value);
    });
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    await _fetch(page: _page + 1);
  }

  Future<void> _fetch({required int page, String? search}) async {
    final query = search ?? state.search;
    final request = ++_request;
    final first = page == 1;
    emit(StudentPickerState(
      loading: first,
      loadingMore: !first,
      students: first ? const [] : state.students,
      hasMore: state.hasMore,
      search: query,
    ));
    try {
      final result = await _repository.searchStudents(_session, search: query, page: page);
      if (isClosed || request != _request) return;
      _page = page;
      emit(StudentPickerState(
        students: first ? result.students : [...state.students, ...result.students],
        hasMore: result.hasMore,
        search: query,
      ));
    } on ApiException catch (error) {
      if (isClosed || request != _request) return;
      emit(StudentPickerState(students: state.students, search: query, error: error.message));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
