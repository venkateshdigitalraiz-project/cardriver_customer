import 'package:equatable/equatable.dart';

abstract class UserWalletEvent extends Equatable {
  const UserWalletEvent();

  @override
  List<Object?> get props => [];
}

class LoadUserWalletEvent extends UserWalletEvent {
  final int page;
  final int limit;

  const LoadUserWalletEvent({this.page = 1, this.limit = 10});

  @override
  List<Object?> get props => [page, limit];
}

class RefreshUserWalletEvent extends UserWalletEvent {
  final int page;
  final int limit;

  const RefreshUserWalletEvent({this.page = 1, this.limit = 10});

  @override
  List<Object?> get props => [page, limit];
}

class FilterWalletTransactionsEvent extends UserWalletEvent {
  final String filter; // 'all', 'credit', 'debit'

  const FilterWalletTransactionsEvent(this.filter);

  @override
  List<Object?> get props => [filter];
}
