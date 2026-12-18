import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/datasources/user_wallet_remote_datasource.dart';
import '../../data/repositories/user_wallet_repository_impl.dart';
import '../../domain/entities/user_wallet_entity.dart';
import '../../domain/usecases/get_user_wallet_usecase.dart';
import '../bloc/user_wallet_bloc.dart';
import '../bloc/user_wallet_event.dart';
import '../bloc/user_wallet_state.dart';

class UserWallet extends StatelessWidget {
  final GetUserWalletUseCase? getUserWalletUseCase;

  const UserWallet({
    super.key,
    this.getUserWalletUseCase,
  });

  @override
  Widget build(BuildContext context) {
    GetUserWalletUseCase? getUC = getUserWalletUseCase;

    if (getUC == null) {
      try {
        getUC = context.read<GetUserWalletUseCase>();
      } catch (_) {}
    }

    if (getUC == null) {
      final repo = UserWalletRepositoryImpl(
        remoteDataSource: UserWalletRemoteDataSourceImpl(),
      );
      getUC = GetUserWalletUseCase(repo);
    }

    return BlocProvider<UserWalletBloc>(
      create: (_) => UserWalletBloc(
        getUserWalletUseCase: getUC!,
      )..add(const LoadUserWalletEvent(page: 1, limit: 10)),
      child: const _UserWalletView(),
    );
  }
}

class _UserWalletView extends StatelessWidget {
  const _UserWalletView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.textPrimaryLight,
            size: 20,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Wallet',
          style: AppTypography.titleLarge.copyWith(
            color: AppColors.textPrimaryLight,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.textPrimaryLight,
            ),
            onPressed: () {
              context.read<UserWalletBloc>().add(
                const LoadUserWalletEvent(page: 1, limit: 10),
              );
            },
          ),
        ],
        centerTitle: false,
      ),
      body: BlocConsumer<UserWalletBloc, UserWalletState>(
        listener: (context, state) {
          if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: AppColors.error,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state.status == UserWalletStatus.loading) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              context.read<UserWalletBloc>().add(
                const RefreshUserWalletEvent(page: 1, limit: 10),
              );
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                _buildBalanceHeroCard(state),
                const SizedBox(height: 16),
                _buildSummaryStatsRow(state.wallet),
                const SizedBox(height: 24),
                _buildTransactionsHeader(),
                const SizedBox(height: 12),
                _buildTransactionsList(state.wallet.transactions),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBalanceHeroCard(UserWalletState state) {
    final balanceText = state.wallet.balance % 1 == 0
        ? '₹${state.wallet.balance.toInt()}'
        : '₹${state.wallet.balance.toStringAsFixed(2)}';

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: AppColors.backgroundDark,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Drivonix Wallet',
                        style: AppTypography.titleMedium.copyWith(
                          color: AppColors.backgroundDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Available Balance',
                        style: AppTypography.bodySmall.copyWith(
                          color: const Color(0xFF334155),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  balanceText,
                  style: const TextStyle(
                    color: AppColors.backgroundDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            '₹${state.wallet.balance.toStringAsFixed(2)}',
            style: AppTypography.displayMedium.copyWith(
              color: AppColors.backgroundDark,
              fontWeight: FontWeight.w900,
              fontSize: 32,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryStatsRow(UserWalletEntity wallet) {
    return Row(
      children: [
        Expanded(
          child: _buildStatTile(
            title: 'Total Added',
            value: '₹${wallet.totalAdded.toStringAsFixed(0)}',
            icon: Icons.south_west_rounded,
            accentColor: AppColors.success,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatTile(
            title: 'Total Spent',
            value: '₹${wallet.totalSpent.toStringAsFixed(0)}',
            icon: Icons.north_east_rounded,
            accentColor: AppColors.primaryDark,
          ),
        ),
      ],
    );
  }

  Widget _buildStatTile({
    required String title,
    required String value,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accentColor, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondaryLight,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTypography.titleMedium.copyWith(
                    color: AppColors.textPrimaryLight,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsHeader() {
    return Text(
      'Transaction History',
      style: AppTypography.titleMedium.copyWith(
        color: AppColors.textPrimaryLight,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _buildTransactionsList(List<WalletTransactionEntity> transactions) {
    if (transactions.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: AppColors.primaryDark,
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No Transactions Yet',
              style: AppTypography.titleMedium.copyWith(
                color: AppColors.textPrimaryLight,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Your wallet top-ups, cashback, and ride payments will appear here.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondaryLight,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: transactions.map((tx) {
        final accentColor = tx.isCredit ? AppColors.success : AppColors.error;
        final formattedDate = DateFormat('dd MMM yyyy • hh:mm a').format(
          tx.createdAt.toLocal(),
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accentColor.withValues(alpha: 0.16)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: accentColor),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              tx.isCredit
                                  ? Icons.south_west_rounded
                                  : Icons.north_east_rounded,
                              color: accentColor,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tx.title,
                                  style: AppTypography.bodyMedium.copyWith(
                                    color: AppColors.textPrimaryLight,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (tx.description.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    tx.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.bodySmall.copyWith(
                                      color: AppColors.textSecondaryLight,
                                      fontSize: 12,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.schedule_rounded,
                                      size: 12,
                                      color: AppColors.textTertiaryLight,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      formattedDate,
                                      style: AppTypography.bodySmall.copyWith(
                                        color: AppColors.textTertiaryLight,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${tx.isCredit ? '+' : '-'}₹${tx.amount.toStringAsFixed(0)}',
                                style: AppTypography.titleMedium.copyWith(
                                  color: accentColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: accentColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  tx.isCredit ? 'Credited' : 'Debited',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: accentColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
