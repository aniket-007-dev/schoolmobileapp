import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:school_erp_app/core/network/api_exception.dart';

/// State for a read-only screen that loads one result: loading, data or a user-safe error.
class LoadState<T> extends Equatable {
  const LoadState({this.loading = false, this.data, this.error = ''});

  final bool loading;
  final T? data;
  final String error;

  bool get hasError => error.isNotEmpty;

  @override
  List<Object?> get props => [loading, data, error];
}

/// Loads one value from [loader]. A reload keeps the previous data on screen until the new
/// result arrives, so a refresh does not flash an empty page.
class LoadCubit<T> extends Cubit<LoadState<T>> {
  LoadCubit(this._loader) : super(const LoadState(loading: true));

  final Future<T> Function() _loader;

  Future<void> load() async {
    emit(LoadState(loading: true, data: state.data));
    try {
      final data = await _loader();
      if (!isClosed) emit(LoadState(data: data));
    } on ApiException catch (error) {
      if (!isClosed) emit(LoadState(data: state.data, error: error.message));
    } catch (_) {
      if (!isClosed) {
        emit(LoadState(data: state.data, error: ApiException.serverMessage));
      }
    }
  }
}
