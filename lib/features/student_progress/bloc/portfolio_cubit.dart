import 'package:school_erp_app/core/bloc/load_cubit.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/session.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';
import 'package:school_erp_app/features/student_progress/repository/student_progress_repository.dart';

/// Loads a portfolio: the signed-in student's own ([studentId] null) or one student a staff
/// member picked. Staff can also add and delete manual entries; the list reloads afterwards.
class PortfolioCubit extends LoadCubit<MyPortfolio> {
  PortfolioCubit(this._repository, this._session, [this.studentId])
      : super(() => studentId == null
            ? _repository.fetchMyPortfolio(_session)
            : _repository.fetchStudentPortfolio(_session, studentId));

  final StudentProgressRepository _repository;
  final Session _session;
  final String? studentId;

  /// Returns null on success, or a message that is safe to show.
  Future<String?> addEntry({
    required String category,
    required String title,
    String description = '',
    String? eventDate,
  }) =>
      _change((id) => _repository.addPortfolioEntry(
            _session,
            id,
            category: category,
            title: title,
            description: description,
            eventDate: eventDate,
          ));

  Future<String?> deleteEntry(String entryId) =>
      _change((id) => _repository.deletePortfolioEntry(_session, id, entryId));

  Future<String?> _change(Future<void> Function(String studentId) action) async {
    final id = studentId;
    if (id == null) return 'Only School staff can change a portfolio.';
    try {
      await action(id);
      await load();
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }
}
