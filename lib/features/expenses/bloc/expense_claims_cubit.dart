import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';
import 'package:school_erp_app/core/session/auth_session_cubit.dart';
import 'package:school_erp_app/features/expenses/data/expense_models.dart';
import 'package:school_erp_app/features/expenses/repository/expense_repository.dart';

class ExpenseClaimsState {
  const ExpenseClaimsState({
    this.loading = true,
    this.busy = false,
    this.error,
    this.actionError,
    this.statusFilter = 'ALL',
    this.categoryFilter = 'ALL',
    this.search = '',
    this.options = const ExpenseOptionsData(),
    this.items = const [],
    this.summary = const ExpenseClaimSummary(),
    this.capabilities = const ExpenseCapabilities(),
  });

  final bool loading;
  final bool busy;
  final String? error;
  final String? actionError;
  final String statusFilter;
  final String categoryFilter;
  final String search;
  final ExpenseOptionsData options;
  final List<ExpenseClaimRecord> items;
  final ExpenseClaimSummary summary;
  final ExpenseCapabilities capabilities;

  ExpenseClaimsState copyWith({
    bool? loading,
    bool? busy,
    String? error,
    bool clearError = false,
    String? actionError,
    bool clearActionError = false,
    String? statusFilter,
    String? categoryFilter,
    String? search,
    ExpenseOptionsData? options,
    List<ExpenseClaimRecord>? items,
    ExpenseClaimSummary? summary,
    ExpenseCapabilities? capabilities,
  }) {
    return ExpenseClaimsState(
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      error: clearError ? null : (error ?? this.error),
      actionError: clearActionError ? null : (actionError ?? this.actionError),
      statusFilter: statusFilter ?? this.statusFilter,
      categoryFilter: categoryFilter ?? this.categoryFilter,
      search: search ?? this.search,
      options: options ?? this.options,
      items: items ?? this.items,
      summary: summary ?? this.summary,
      capabilities: capabilities ?? this.capabilities,
    );
  }
}

class ExpenseClaimsCubit extends Cubit<ExpenseClaimsState> {
  ExpenseClaimsCubit(this._repo, this._auth) : super(const ExpenseClaimsState());

  final ExpenseRepository _repo;
  final AuthSessionCubit _auth;
  bool _optionsLoaded = false;

  Future<void> load({
    String? statusFilter,
    String? categoryFilter,
    String? search,
    bool refreshOptions = false,
  }) async {
    final session = _auth.state.session;
    if (session == null) {
      emit(state.copyWith(loading: false, error: 'Please sign in again.'));
      return;
    }

    final nextStatus = statusFilter ?? state.statusFilter;
    final nextCategory = categoryFilter ?? state.categoryFilter;
    final nextSearch = search ?? state.search;

    emit(
      state.copyWith(
        loading: true,
        clearError: true,
        clearActionError: true,
        statusFilter: nextStatus,
        categoryFilter: nextCategory,
        search: nextSearch,
      ),
    );

    try {
      final needsOptions = !_optionsLoaded || refreshOptions;
      final results = await Future.wait<Object?>([
        if (needsOptions) _repo.fetchOptions(session),
        _repo.fetchMyClaims(
          session,
          status: nextStatus,
          category: nextCategory,
          search: nextSearch,
        ),
      ]);

      if (isClosed) return;
      final nextOptions = needsOptions ? results[0]! as ExpenseOptionsData : state.options;
      final pageData =
          (needsOptions ? results[1] : results[0])! as ExpenseClaimsPageData;
      _optionsLoaded = true;

      emit(
        state.copyWith(
          loading: false,
          options: nextOptions,
          items: pageData.items,
          summary: pageData.summary,
          capabilities: pageData.capabilities,
          clearError: true,
        ),
      );
    } on ApiException catch (err) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: err.message));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: 'Unable to load expense claims.'));
    }
  }

  Future<bool> saveClaim({
    String? claimId,
    required String title,
    required String category,
    required String expenseDate,
    required double amount,
    required String paymentMode,
    required String description,
    String? locationId,
    String? merchantName,
    String? receiptNumber,
    String? receiptUrl,
    bool submitNow = false,
  }) async {
    final session = _auth.state.session;
    if (session == null || state.busy) return false;

    emit(state.copyWith(busy: true, clearActionError: true));
    try {
      if (claimId == null || claimId.isEmpty) {
        await _repo.createClaim(
          session,
          title: title,
          category: category,
          expenseDate: expenseDate,
          amount: amount,
          paymentMode: paymentMode,
          description: description,
          locationId: locationId,
          merchantName: merchantName,
          receiptNumber: receiptNumber,
          receiptUrl: receiptUrl,
          submitNow: submitNow,
        );
      } else {
        await _repo.updateClaim(
          session,
          claimId,
          title: title,
          category: category,
          expenseDate: expenseDate,
          amount: amount,
          paymentMode: paymentMode,
          description: description,
          locationId: locationId,
          merchantName: merchantName,
          receiptNumber: receiptNumber,
          receiptUrl: receiptUrl,
          submitNow: submitNow,
        );
      }
      if (isClosed) return true;
      emit(state.copyWith(busy: false));
      await load();
      return true;
    } on ApiException catch (err) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, actionError: err.message));
      return false;
    } catch (_) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, actionError: 'Could not save expense claim.'));
      return false;
    }
  }

  Future<bool> submitClaim(String claimId) async {
    final session = _auth.state.session;
    if (session == null || state.busy) return false;
    emit(state.copyWith(busy: true, clearActionError: true));
    try {
      await _repo.submitClaim(session, claimId);
      if (isClosed) return true;
      emit(state.copyWith(busy: false));
      await load();
      return true;
    } on ApiException catch (err) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, actionError: err.message));
      return false;
    } catch (_) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, actionError: 'Could not submit expense claim.'));
      return false;
    }
  }

  Future<bool> deleteClaim(String claimId) async {
    final session = _auth.state.session;
    if (session == null || state.busy) return false;
    emit(state.copyWith(busy: true, clearActionError: true));
    try {
      await _repo.deleteClaim(session, claimId);
      if (isClosed) return true;
      emit(state.copyWith(busy: false));
      await load();
      return true;
    } on ApiException catch (err) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, actionError: err.message));
      return false;
    } catch (_) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, actionError: 'Could not delete draft claim.'));
      return false;
    }
  }
}
