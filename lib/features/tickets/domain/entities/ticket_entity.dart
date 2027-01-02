import 'package:equatable/equatable.dart';

class TicketMessageEntity extends Equatable {
  final String id;
  final String? ticketId;
  final String? ticketMongoId;
  final String senderRole;
  final String senderName;
  final String message;
  final DateTime createdAt;

  const TicketMessageEntity({
    required this.id,
    this.ticketId,
    this.ticketMongoId,
    required this.senderRole,
    this.senderName = '',
    required this.message,
    required this.createdAt,
  });

  bool get isCustomer {
    final role = senderRole.trim().toLowerCase();
    return role == 'customer' || role == 'user' || role == 'me';
  }

  @override
  List<Object?> get props => [
        id,
        ticketId,
        ticketMongoId,
        senderRole,
        senderName,
        message,
        createdAt,
      ];
}

class TicketEntity extends Equatable {
  final String id;
  final String ticketNumber;
  final String category;
  final String? bookingId;
  final String priority;
  final String subject;
  final String message;
  final String status;
  final DateTime createdAt;
  final List<TicketMessageEntity> replies;

  const TicketEntity({
    required this.id,
    required this.ticketNumber,
    required this.category,
    this.bookingId,
    required this.priority,
    required this.subject,
    required this.message,
    required this.status,
    required this.createdAt,
    this.replies = const [],
  });

  @override
  List<Object?> get props => [
        id,
        ticketNumber,
        category,
        bookingId,
        priority,
        subject,
        message,
        status,
        createdAt,
        replies,
      ];
}
