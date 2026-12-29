import '../../domain/entities/driver_job_item.dart';
import '../../domain/entities/driver_job_response.dart';
import '../../domain/entities/home_data.dart';
import '../../domain/entities/valet_event_booking_item.dart';
import '../../domain/entities/valet_event_booking_response.dart';
import '../../domain/repositories/home_repository.dart';
import '../datasources/home_remote_datasource.dart';

class HomeRepositoryImpl implements HomeRepository {
  final HomeRemoteDataSource remoteDataSource;

  HomeRepositoryImpl({required this.remoteDataSource});

  @override
  Future<ValetEventBookingResponse> addValetEventBooking(
      ValetEventBookingItem booking) async {
    return await remoteDataSource.addValetEventBooking(booking);
  }

  @override
  Future<Map<String, dynamic>> verifyValetBookingPayment({
    required String bookingId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    return await remoteDataSource.verifyValetBookingPayment(
      bookingId: bookingId,
      razorpayOrderId: razorpayOrderId,
      razorpayPaymentId: razorpayPaymentId,
      razorpaySignature: razorpaySignature,
    );
  }

  @override
  Future<DriverJobResponse> postDriverJob(DriverJobItem job) async {
    return await remoteDataSource.postDriverJob(job);
  }

  @override
  Future<HomeData> getHomeData() async {
    return await remoteDataSource.getHomeData();
  }
}

