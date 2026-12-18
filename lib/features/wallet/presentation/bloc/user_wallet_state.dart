import 'package:equatable/equatable.dart';
import '../../domain/entities/user_wallet_entity.dart';

enum UserWalletStatus { initial, loading, loaded, error }

class UserWalletState extends Equatable {
  final UserWalletStatus status;
  final UserWalletEntity wallet;
  final String selectedFilter;
  final String? errorMessage;

  const UserWalletState({
    this.status = UserWalletStatus.initial,
    this.wallet = const UserWalletEntity(),
    this.selectedFilter = 'all',
    this.errorMessage,
  });

  List<WalletTransactionEntity> get filteredTransactions {
    if (selectedFilter == 'credit') {
      return wallet.transactions.where((t) => t.isCredit).toList();
    }
    if (selectedFilter == 'debit') {
      return wallet.transactions.where((t) => !t.isCredit).toList();
    }
    return wallet.transactions;
  }

  UserWalletState copyWith({
    UserWalletStatus? status,
    UserWalletEntity? wallet,
    String? selectedFilter,
    String? errorMessage,
    bool clearError = false,
  }) {
    return UserWalletState(
      status: status ?? this.status,
      wallet: wallet ?? this.wallet,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        wallet,
        selectedFilter,
        errorMessage,
      ];
}
