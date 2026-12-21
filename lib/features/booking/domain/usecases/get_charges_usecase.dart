import '../entities/charges_entity.dart';
import '../repositories/booking_repository.dart';

class GetChargesUseCase {
  final BookingRepository repository;

  GetChargesUseCase(this.repository);

  Future<ChargesEntity> call({bool forceRefresh = false}) async {
    return await repository.getCharges(forceRefresh: forceRefresh);
  }
}
