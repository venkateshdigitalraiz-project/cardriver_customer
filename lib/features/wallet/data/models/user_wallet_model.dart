import '../../domain/entities/user_wallet_entity.dart';

class WalletTransactionModel extends WalletTransactionEntity {
  const WalletTransactionModel({
    required super.id,
    required super.title,
    required super.description,
    required super.amount,
    required super.isCredit,
    required super.createdAt,
    super.status = 'completed',
  });

  factory WalletTransactionModel.fromJson(Map<String, dynamic> json) {
    final rawEntry = (json['entryType'] ?? json['type'] ?? '')
        .toString()
        .toLowerCase();
    final rawTxnType = (json['transactionType'] ?? '').toString().toLowerCase();
    final bookingCode = (json['bookingCode'] ?? '').toString().trim();

    final bool credit = json['isCredit'] is bool
        ? json['isCredit'] as bool
        : (rawEntry == 'credit' ||
            (rawEntry.isEmpty &&
                (rawTxnType == 'topup' ||
                    rawTxnType == 'wallet_recharge' ||
                    rawTxnType == 'cashback' ||
                    rawTxnType == 'refund' ||
                    rawTxnType == 'referral_reward')));

    String resolvedTitle = json['title']?.toString().trim() ?? '';
    if (resolvedTitle.isEmpty) {
      if (rawTxnType.isNotEmpty) {
        final pretty = rawTxnType
            .split('_')
            .where((w) => w.isNotEmpty)
            .map((w) => w[0].toUpperCase() + w.substring(1))
            .join(' ');
        resolvedTitle =
            bookingCode.isNotEmpty ? '$pretty • $bookingCode' : pretty;
      } else {
        resolvedTitle = credit ? 'Wallet Credit' : 'Wallet Debit';
      }
    }

    return WalletTransactionModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      title: resolvedTitle,
      description:
          (json['description'] ?? json['remarks'] ?? '').toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      isCredit: credit,
      createdAt: DateTime.tryParse(
            (json['createdAt'] ?? json['timestamp'] ?? '').toString(),
          ) ??
          DateTime.now(),
      status: json['status']?.toString() ?? 'completed',
    );
  }
}

class UserWalletModel extends UserWalletEntity {
  const UserWalletModel({
    super.balance = 0.0,
    super.totalAdded = 0.0,
    super.totalSpent = 0.0,
    super.currency = 'INR',
    super.transactions = const [],
  });

  factory UserWalletModel.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    final rawUser = rawData['user'] is Map
        ? Map<String, dynamic>.from(rawData['user'] as Map)
        : rawData;
    final rawWallet = rawUser['wallet'] is Map
        ? Map<String, dynamic>.from(rawUser['wallet'] as Map)
        : rawUser;

    final num? balanceNum = (rawWallet['walletBalance'] ??
            rawWallet['balance'] ??
            rawUser['walletBalance'] ??
            rawData['walletBalance'])
        as num?;

    final rawTx =
        rawWallet['transactions'] ?? rawData['transactions'] ?? const [];
    final List<WalletTransactionModel> parsedTransactions = rawTx is List
        ? rawTx
            .whereType<Map>()
            .map(
              (item) => WalletTransactionModel.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .toList()
        : const [];

    double added = (rawWallet['totalAdded'] as num?)?.toDouble() ?? 0.0;
    double spent = (rawWallet['totalSpent'] as num?)?.toDouble() ?? 0.0;
    if (added == 0.0 && spent == 0.0 && parsedTransactions.isNotEmpty) {
      for (final tx in parsedTransactions) {
        if (tx.isCredit) {
          added += tx.amount;
        } else {
          spent += tx.amount;
        }
      }
    }

    return UserWalletModel(
      balance: balanceNum?.toDouble() ?? 0.0,
      totalAdded: added,
      totalSpent: spent,
      currency: rawWallet['currency']?.toString() ?? 'INR',
      transactions: parsedTransactions,
    );
  }
}
