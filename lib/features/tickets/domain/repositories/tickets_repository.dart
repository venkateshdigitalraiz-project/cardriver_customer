import '../entities/ticket_entity.dart';

abstract class TicketsRepository {
  Future<List<TicketEntity>> getTickets({
    int page = 1,
    int limit = 10,
    String? status,
    String? search,
  });

  Future<TicketEntity> createSupportTicket({
    required String category,
    required String subject,
    required String message,
    String? bookingId,
    required String priority,
  });

  Future<List<TicketMessageEntity>> getTicketMessages({
    required String ticketId,
  });

  Future<TicketMessageEntity> replyToTicket({
    required String ticketId,
    required String message,
  });
}
