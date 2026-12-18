import '../../domain/entities/user_wallet_entity.dart';
import '../../domain/repositories/user_wallet_repository.dart';
import '../datasources/user_wallet_remote_datasource.dart';

class UserWalletRepositoryImpl implements UserWalletRepository {
  final UserWalletRemoteDataSource remoteDataSource;

  UserWalletRepositoryImpl({required this.remoteDataSource});

  @override
  Future<UserWalletEntity> getUserWallet({int page = 1, int limit = 10}) async {
    return await remoteDataSource.getUserWallet(page: page, limit: limit);
  }
}
