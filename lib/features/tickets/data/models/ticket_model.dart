import '../../domain/entities/ticket_entity.dart';

class TicketMessageModel extends TicketMessageEntity {
  const TicketMessageModel({
    required super.id,
    super.ticketId,
    super.ticketMongoId,
    required super.senderRole,
    super.senderName = '',
    required super.message,
    required super.createdAt,
  });

  factory TicketMessageModel.fromJson(Map<String, dynamic> json) {
    final createdRaw = (json['createdAt'] ?? json['timestamp'])?.toString();
    final createdAt = createdRaw != null
        ? (DateTime.tryParse(createdRaw) ?? DateTime.now())
        : DateTime.now();

    return TicketMessageModel(
      id: (json['_id'] ?? json['id'] ?? createdAt.millisecondsSinceEpoch)
          .toString(),
      ticketId: json['ticketId']?.toString(),
      ticketMongoId: json['ticketMongoId']?.toString(),
      senderRole:
          (json['sender'] ?? json['senderRole'] ?? json['role'] ?? 'admin')
              .toString(),
      senderName: (json['senderName'] ?? '').toString(),
      message: (json['text'] ?? json['message'] ?? json['reply'] ?? '')
          .toString(),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (ticketId != null) 'ticketId': ticketId,
      if (ticketMongoId != null) 'ticketMongoId': ticketMongoId,
      'sender': senderRole,
      if (senderName.isNotEmpty) 'senderName': senderName,
      'text': message,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}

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
    super.replies = const [],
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

    final List<TicketMessageEntity> parsedReplies = [];
    final rawReplies =
        json['replies'] ?? json['messages'] ?? json['conversation'];
    if (rawReplies is List) {
      for (final item in rawReplies) {
        if (item is Map) {
          parsedReplies.add(
            TicketMessageModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    } else {
      final singleReply =
          (json['adminReply'] ?? json['reply'] ?? json['response'])
              ?.toString()
              .trim();
      if (singleReply != null && singleReply.isNotEmpty) {
        parsedReplies.add(
          TicketMessageModel(
            id: '${id}_admin_reply',
            senderRole: 'admin',
            senderName: 'Support Team',
            message: singleReply,
            createdAt: createdAt,
          ),
        );
      }
    }

    return TicketModel(
      id: id.isNotEmpty
          ? id
          : DateTime.now().millisecondsSinceEpoch.toString(),
      ticketNumber: ticketNumber.isNotEmpty ? ticketNumber : 'TK-NEW',
      category: (json['category'] ?? 'General').toString(),
      bookingId: (bookingRaw != null && bookingRaw.isNotEmpty)
          ? bookingRaw
          : null,
      priority: (json['priority'] ?? 'Medium').toString(),
      subject: (json['subject'] ?? json['title'] ?? '').toString(),
      message: (json['message'] ?? json['description'] ?? '').toString(),
      status: (json['status'] ?? 'Open').toString(),
      createdAt: createdAt,
      replies: parsedReplies,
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
      if (replies.isNotEmpty)
        'replies': replies
            .map(
              (r) => TicketMessageModel(
                id: r.id,
                ticketId: r.ticketId,
                ticketMongoId: r.ticketMongoId,
                senderRole: r.senderRole,
                senderName: r.senderName,
                message: r.message,
                createdAt: r.createdAt,
              ).toJson(),
            )
            .toList(),
    };
  }
}
