import 'package:equatable/equatable.dart';
import '../repositories/jobs_repository.dart';

class VerifyJobPaymentParams extends Equatable {
  final String jobId;
  final String razorpayOrderId;
  final String razorpayPaymentId;
  final String razorpaySignature;

  const VerifyJobPaymentParams({
    required this.jobId,
    required this.razorpayOrderId,
    required this.razorpayPaymentId,
    required this.razorpaySignature,
  });

  @override
  List<Object?> get props => [
        jobId,
        razorpayOrderId,
        razorpayPaymentId,
        razorpaySignature,
      ];
}

class VerifyJobPaymentUseCase {
  final JobsRepository repository;

  VerifyJobPaymentUseCase(this.repository);

  Future<Map<String, dynamic>> call(VerifyJobPaymentParams params) async {
    return await repository.verifyJobPayment(
      jobId: params.jobId,
      razorpayOrderId: params.razorpayOrderId,
      razorpayPaymentId: params.razorpayPaymentId,
      razorpaySignature: params.razorpaySignature,
    );
  }
}
