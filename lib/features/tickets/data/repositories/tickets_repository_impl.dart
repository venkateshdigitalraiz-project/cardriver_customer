import '../../domain/entities/ticket_entity.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../datasources/tickets_remote_datasource.dart';

class TicketsRepositoryImpl implements TicketsRepository {
  final TicketsRemoteDataSource remoteDataSource;

  TicketsRepositoryImpl({required this.remoteDataSource});

  @override
  Future<List<TicketEntity>> getTickets({
    int page = 1,
    int limit = 10,
    String? status,
    String? search,
  }) async {
    return await remoteDataSource.getTickets(
      page: page,
      limit: limit,
      status: status,
      search: search,
    );
  }

  @override
  Future<TicketEntity> createSupportTicket({
    required String category,
    required String subject,
    required String message,
    String? bookingId,
    required String priority,
  }) async {
    return await remoteDataSource.createSupportTicket(
      category: category,
      subject: subject,
      message: message,
      bookingId: bookingId,
      priority: priority,
    );
  }

  @override
  Future<List<TicketMessageEntity>> getTicketMessages({
    required String ticketId,
  }) async {
    return await remoteDataSource.getTicketMessages(ticketId: ticketId);
  }

  @override
  Future<TicketMessageEntity> replyToTicket({
    required String ticketId,
    required String message,
  }) async {
    return await remoteDataSource.replyToTicket(
      ticketId: ticketId,
      message: message,
    );
  }
}
