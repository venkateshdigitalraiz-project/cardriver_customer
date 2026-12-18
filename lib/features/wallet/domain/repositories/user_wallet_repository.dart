import '../entities/user_wallet_entity.dart';

abstract class UserWalletRepository {
  Future<UserWalletEntity> getUserWallet({int page = 1, int limit = 10});
}
