import '../entities/user_wallet_entity.dart';
import '../repositories/user_wallet_repository.dart';

class GetUserWalletUseCase {
  final UserWalletRepository repository;

  GetUserWalletUseCase(this.repository);

  Future<UserWalletEntity> call({int page = 1, int limit = 10}) async {
    return await repository.getUserWallet(page: page, limit: limit);
  }
}
