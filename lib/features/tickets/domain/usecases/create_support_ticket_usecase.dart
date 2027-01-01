import '../entities/ticket_entity.dart';
import '../repositories/tickets_repository.dart';

class CreateSupportTicketUseCase {
  final TicketsRepository repository;

  CreateSupportTicketUseCase(this.repository);

  Future<TicketEntity> call({
    required String category,
    required String subject,
    required String message,
    String? bookingId,
    required String priority,
  }) async {
    return await repository.createSupportTicket(
      category: category,
      subject: subject,
      message: message,
      bookingId: bookingId,
      priority: priority,
    );
  }
}
