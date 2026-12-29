import '../entities/booking_rate_config_entity.dart';
import '../entities/booking_entity.dart';
import '../entities/booking_detail_entity.dart';
import '../entities/charges_entity.dart';

abstract class BookingRepository {
  Future<BookingRateConfigEntity> getRateConfig();
  Future<ChargesEntity> getCharges({bool forceRefresh = false});
  Future<Map<String, dynamic>> submitBooking(Map<String, dynamic> payload);
  Future<BookingListResponseEntity> getDriverBookings({
    int page = 1,
    int limit = 5,
    String status = '',
    String startDate = '',
    String endDate = '',
    String search = '',
  });
  Future<BookingDetailEntity> getBookingDetail(String bookingId);
  Future<void> cancelBooking({
    required String bookingId,
    String reason = 'Change of plans',
  });
  Future<Map<String, dynamic>> verifyBookingPayment({
    required String bookingId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  });
}

