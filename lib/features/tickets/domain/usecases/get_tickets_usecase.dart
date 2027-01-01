import '../entities/ticket_entity.dart';
import '../repositories/tickets_repository.dart';

class GetTicketsUseCase {
  final TicketsRepository repository;

  GetTicketsUseCase(this.repository);

  Future<List<TicketEntity>> call({
    int page = 1,
    int limit = 10,
    String? status,
    String? search,
  }) async {
    return await repository.getTickets(
      page: page,
      limit: limit,
      status: status,
      search: search,
    );
  }
}
