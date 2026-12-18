import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/get_user_wallet_usecase.dart';
import 'user_wallet_event.dart';
import 'user_wallet_state.dart';

class UserWalletBloc extends Bloc<UserWalletEvent, UserWalletState> {
  final GetUserWalletUseCase getUserWalletUseCase;

  UserWalletBloc({required this.getUserWalletUseCase})
      : super(const UserWalletState()) {
    on<LoadUserWalletEvent>(_onLoadWallet);
    on<RefreshUserWalletEvent>(_onRefreshWallet);
    on<FilterWalletTransactionsEvent>(_onFilterTransactions);
  }

  Future<void> _onLoadWallet(
    LoadUserWalletEvent event,
    Emitter<UserWalletState> emit,
  ) async {
    emit(state.copyWith(
      status: UserWalletStatus.loading,
      clearError: true,
    ));

    try {
      final wallet = await getUserWalletUseCase(
        page: event.page,
        limit: event.limit,
      );
      emit(state.copyWith(
        status: UserWalletStatus.loaded,
        wallet: wallet,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: UserWalletStatus.error,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      ));
    }
  }

  Future<void> _onRefreshWallet(
    RefreshUserWalletEvent event,
    Emitter<UserWalletState> emit,
  ) async {
    try {
      final wallet = await getUserWalletUseCase(
        page: event.page,
        limit: event.limit,
      );
      emit(state.copyWith(
        status: UserWalletStatus.loaded,
        wallet: wallet,
        clearError: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: UserWalletStatus.error,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      ));
    }
  }

  void _onFilterTransactions(
    FilterWalletTransactionsEvent event,
    Emitter<UserWalletState> emit,
  ) {
    emit(state.copyWith(
      selectedFilter: event.filter,
      clearError: true,
    ));
  }
}
