import '../../domain/entities/rating_entity.dart';

class RatingModel extends RatingEntity {
  const RatingModel({
    required super.bookingId,
    required super.rating,
    super.tags = const [],
    super.comment = '',
    super.tipAmount = 0.0,
    super.driverId,
    super.driverName,
  });

  Map<String, dynamic> toJson() {
    return {
      'bookingId': bookingId,
      'rating': rating % 1 == 0 ? rating.toInt() : rating,
      'comment': comment,
      'tags': tags,
    };
  }

  factory RatingModel.fromEntity(RatingEntity entity) {
    return RatingModel(
      bookingId: entity.bookingId,
      rating: entity.rating,
      tags: entity.tags,
      comment: entity.comment,
      tipAmount: entity.tipAmount,
      driverId: entity.driverId,
      driverName: entity.driverName,
    );
  }
}

