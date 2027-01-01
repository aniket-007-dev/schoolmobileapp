import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/features/payroll/data/payroll_models.dart';
import 'package:school_erp_app/features/payroll/repository/payroll_repository.dart';

String currentPayrollMonth() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
}

class MyPayrollState {
  MyPayrollState({
    String? period,
    this.loading = true,
    this.busy = false,
    this.error,
    this.actionError,
    this.data,
  }) : period = period ?? currentPayrollMonth();

  final String period;
  final bool loading;
  final bool busy;
  final String? error;
  final String? actionError;
  final MyPayrollData? data;

  MyPayrollState copyWith({
    String? period,
    bool? loading,
    bool? busy,
    String? error,
    bool clearError = false,
    String? actionError,
    bool clearActionError = false,
    MyPayrollData? data,
  }) {
    return MyPayrollState(
      period: period ?? this.period,
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
      actionError: clearActionError ? null : (actionError ?? this.actionError),
      data: data ?? this.data,
    );
  }
}

class MyPayrollCubit extends Cubit<MyPayrollState> {
  MyPayrollCubit(this._repo, this._auth) : super(MyPayrollState());

  final PayrollRepository _repo;
  final AuthSessionCubit _auth;

  Future<void> load([String? period]) async {
    final session = _auth.state.session;
    if (session == null) {
      emit(state.copyWith(loading: false, error: 'Please sign in again.'));
      return;
    }

    final targetPeriod = period ?? state.period;
    emit(
      state.copyWith(
        period: targetPeriod,
        loading: true,
        clearError: true,
        clearActionError: true,
      ),
    );

    try {
      final result = await _repo.fetchMyPayroll(session, targetPeriod);
      if (isClosed) return;
      emit(state.copyWith(loading: false, data: result, clearError: true));
    } on ApiException catch (err) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: err.message));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: 'Unable to load payroll details.'));
    }
  }

  Future<bool> requestAdvance({
    required String period,
    required double amount,
    required double installment,
    required String reason,
  }) async {
    final session = _auth.state.session;
    if (session == null || state.busy) return false;
    emit(state.copyWith(busy: true, clearActionError: true));
    try {
      await _repo.requestAdvance(
        session,
        period: period,
        amount: amount,
        installment: installment,
        reason: reason,
      );
      if (isClosed) return true;
      emit(state.copyWith(busy: false));
      await load(state.period);
      return true;
    } on ApiException catch (err) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, actionError: err.message));
      return false;
    } catch (_) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, actionError: 'Could not submit advance request.'));
      return false;
    }
  }

  Future<String?> inspectDocument(String id) async {
    final session = _auth.state.session;
    if (session == null || state.busy) return null;
    emit(state.copyWith(busy: true, clearActionError: true));
    try {
      final doc = await _repo.fetchMyDocument(session, id);
      if (isClosed) return null;
      emit(state.copyWith(busy: false));
      final kb = (doc.sizeBytes / 1024).ceil();
      return '${doc.name} ($kb KB) verified. Download PDF from the web portal.';
    } on ApiException catch (err) {
      if (isClosed) return null;
      emit(state.copyWith(busy: false, actionError: err.message));
      return null;
    } catch (_) {
      if (isClosed) return null;
      emit(state.copyWith(busy: false, actionError: 'Unable to fetch document.'));
      return null;
    }
  }
}
