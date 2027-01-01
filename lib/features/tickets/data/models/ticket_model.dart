import '../../domain/entities/ticket_entity.dart';

class TicketModel extends TicketEntity {
  const TicketModel({
    required super.id,
    required super.ticketNumber,
    required super.category,
    super.bookingId,
    required super.priority,
    required super.subject,
    required super.message,
    required super.status,
    required super.createdAt,
  });

  factory TicketModel.fromJson(Map<String, dynamic> json) {
    final id = (json['_id'] ?? json['id'] ?? '').toString();
    final ticketNumber =
        (json['ticketId'] ?? json['ticketNumber'] ?? (id.isNotEmpty ? id : ''))
            .toString();
    final createdRaw = json['createdAt']?.toString();
    final createdAt = createdRaw != null
        ? (DateTime.tryParse(createdRaw) ?? DateTime.now())
        : DateTime.now();
    final bookingRaw = json['bookingId']?.toString().trim();

    return TicketModel(
      id: id.isNotEmpty
          ? id
          : DateTime.now().millisecondsSinceEpoch.toString(),
      ticketNumber: ticketNumber.isNotEmpty
          ? (ticketNumber.startsWith('#') ? ticketNumber : '#$ticketNumber')
          : '#TK-NEW',
      category: (json['category'] ?? 'General').toString(),
      bookingId: (bookingRaw != null && bookingRaw.isNotEmpty)
          ? bookingRaw
          : null,
      priority: (json['priority'] ?? 'Medium').toString(),
      subject: (json['subject'] ?? json['title'] ?? '').toString(),
      message: (json['message'] ?? json['description'] ?? '').toString(),
      status: (json['status'] ?? 'Open').toString(),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'ticketNumber': ticketNumber,
      'category': category,
      if (bookingId != null && bookingId!.isNotEmpty) 'bookingId': bookingId,
      'priority': priority,
      'subject': subject,
      'message': message,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}
