import 'package:equatable/equatable.dart';

class WalletTransactionEntity extends Equatable {
  final String id;
  final String title;
  final String description;
  final double amount;
  final bool isCredit;
  final DateTime createdAt;
  final String status;

  const WalletTransactionEntity({
    required this.id,
    required this.title,
    required this.description,
    required this.amount,
    required this.isCredit,
    required this.createdAt,
    this.status = 'completed',
  });

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        amount,
        isCredit,
        createdAt,
        status,
      ];
}

class UserWalletEntity extends Equatable {
  final double balance;
  final double totalAdded;
  final double totalSpent;
  final String currency;
  final List<WalletTransactionEntity> transactions;

  const UserWalletEntity({
    this.balance = 0.0,
    this.totalAdded = 0.0,
    this.totalSpent = 0.0,
    this.currency = 'INR',
    this.transactions = const [],
  });

  UserWalletEntity copyWith({
    double? balance,
    double? totalAdded,
    double? totalSpent,
    String? currency,
    List<WalletTransactionEntity>? transactions,
  }) {
    return UserWalletEntity(
      balance: balance ?? this.balance,
      totalAdded: totalAdded ?? this.totalAdded,
      totalSpent: totalSpent ?? this.totalSpent,
      currency: currency ?? this.currency,
      transactions: transactions ?? this.transactions,
    );
  }

  @override
  List<Object?> get props => [
        balance,
        totalAdded,
        totalSpent,
        currency,
        transactions,
      ];
}
