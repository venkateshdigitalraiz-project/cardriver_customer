import 'package:equatable/equatable.dart';

abstract class TicketsEvent extends Equatable {
  const TicketsEvent();

  @override
  List<Object?> get props => [];
}

class LoadTicketsEvent extends TicketsEvent {
  final int page;
  final int limit;
  final String? status;
  final String? search;

  const LoadTicketsEvent({
    this.page = 1,
    this.limit = 10,
    this.status,
    this.search,
  });

  @override
  List<Object?> get props => [page, limit, status, search];
}

class LoadMoreTicketsEvent extends TicketsEvent {
  const LoadMoreTicketsEvent();
}

class CreateSupportTicketEvent extends TicketsEvent {
  final String category;
  final String subject;
  final String message;
  final String? bookingId;
  final String priority;

  const CreateSupportTicketEvent({
    required this.category,
    required this.subject,
    required this.message,
    this.bookingId,
    required this.priority,
  });

  @override
  List<Object?> get props => [category, subject, message, bookingId, priority];
}

class LoadTicketMessagesEvent extends TicketsEvent {
  final String ticketId;

  const LoadTicketMessagesEvent({required this.ticketId});

  @override
  List<Object?> get props => [ticketId];
}

class ReplyTicketEvent extends TicketsEvent {
  final String ticketId;
  final String message;

  const ReplyTicketEvent({
    required this.ticketId,
    required this.message,
  });

  @override
  List<Object?> get props => [ticketId, message];
}
