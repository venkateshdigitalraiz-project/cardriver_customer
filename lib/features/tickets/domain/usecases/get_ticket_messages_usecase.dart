import '../entities/ticket_entity.dart';
import '../repositories/tickets_repository.dart';

class GetTicketMessagesUseCase {
  final TicketsRepository repository;

  GetTicketMessagesUseCase(this.repository);

  Future<List<TicketMessageEntity>> call({required String ticketId}) async {
    return await repository.getTicketMessages(ticketId: ticketId);
  }
}
