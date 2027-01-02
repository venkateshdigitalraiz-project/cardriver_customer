import '../entities/ticket_entity.dart';
import '../repositories/tickets_repository.dart';

class ReplyTicketUseCase {
  final TicketsRepository repository;

  ReplyTicketUseCase(this.repository);

  Future<TicketMessageEntity> call({
    required String ticketId,
    required String message,
  }) async {
    return await repository.replyToTicket(
      ticketId: ticketId,
      message: message,
    );
  }
}
