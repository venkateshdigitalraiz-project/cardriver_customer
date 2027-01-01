import 'package:equatable/equatable.dart';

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
      ];
}
