import 'package:equatable/equatable.dart';
import '../../domain/entities/create_job_request_entity.dart';

abstract class PostJobEvent extends Equatable {
  const PostJobEvent();

  @override
  List<Object?> get props => [];
}

class LoadJobChargesEvent extends PostJobEvent {
  const LoadJobChargesEvent();
}

class JobChargesUpdatedFromCacheEvent extends PostJobEvent {
  final dynamic charges;

  const JobChargesUpdatedFromCacheEvent(this.charges);

  @override
  List<Object?> get props => [charges];
}

class SubmitJobPostEvent extends PostJobEvent {
  final CreateJobRequestEntity request;

  const SubmitJobPostEvent(this.request);

  @override
  List<Object?> get props => [request];
}

class ResetJobPostEvent extends PostJobEvent {
  const ResetJobPostEvent();
}

class VerifyJobPaymentEvent extends PostJobEvent {
  final String jobId;
  final String razorpayOrderId;
  final String razorpayPaymentId;
  final String razorpaySignature;

  const VerifyJobPaymentEvent({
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

class ResetJobPaymentVerificationEvent extends PostJobEvent {
  const ResetJobPaymentVerificationEvent();
}

