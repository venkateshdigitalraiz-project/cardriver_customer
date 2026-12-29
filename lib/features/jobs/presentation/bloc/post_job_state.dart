import 'package:equatable/equatable.dart';
import '../../domain/entities/job_post_response_entity.dart';
import '../../../booking/domain/entities/charges_entity.dart';

enum PostJobStatus { initial, loading, success, failure }

class PostJobState extends Equatable {
  final PostJobStatus status;
  final String? errorMessage;
  final JobPostResponseEntity? response;
  final List<PermanentJobChargeEntity> permanentJobs;
  final double jobPostingFee;
  final bool isLoadingCharges;
  final bool isVerifyingPayment;
  final bool paymentVerified;
  final String? paymentVerifyError;
  final Map<String, dynamic>? paymentVerifyResponse;

  const PostJobState({
    this.status = PostJobStatus.initial,
    this.errorMessage,
    this.response,
    this.permanentJobs = const [],
    this.jobPostingFee = 0.0,
    this.isLoadingCharges = false,
    this.isVerifyingPayment = false,
    this.paymentVerified = false,
    this.paymentVerifyError,
    this.paymentVerifyResponse,
  });

  bool get isLoading => status == PostJobStatus.loading;
  bool get isSuccess => status == PostJobStatus.success;
  bool get isFailure => status == PostJobStatus.failure;

  PostJobState copyWith({
    PostJobStatus? status,
    String? errorMessage,
    JobPostResponseEntity? response,
    List<PermanentJobChargeEntity>? permanentJobs,
    double? jobPostingFee,
    bool? isLoadingCharges,
    bool? isVerifyingPayment,
    bool? paymentVerified,
    String? paymentVerifyError,
    Map<String, dynamic>? paymentVerifyResponse,
    bool clearError = false,
    bool clearResponse = false,
    bool clearPaymentVerifyError = false,
    bool clearPaymentVerifyResponse = false,
  }) {
    return PostJobState(
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      response: clearResponse ? null : (response ?? this.response),
      permanentJobs: permanentJobs ?? this.permanentJobs,
      jobPostingFee: jobPostingFee ?? this.jobPostingFee,
      isLoadingCharges: isLoadingCharges ?? this.isLoadingCharges,
      isVerifyingPayment: isVerifyingPayment ?? this.isVerifyingPayment,
      paymentVerified: paymentVerified ?? this.paymentVerified,
      paymentVerifyError: clearPaymentVerifyError
          ? null
          : (paymentVerifyError ?? this.paymentVerifyError),
      paymentVerifyResponse: clearPaymentVerifyResponse
          ? null
          : (paymentVerifyResponse ?? this.paymentVerifyResponse),
    );
  }

  @override
  List<Object?> get props => [
        status,
        errorMessage,
        response,
        permanentJobs,
        jobPostingFee,
        isLoadingCharges,
        isVerifyingPayment,
        paymentVerified,
        paymentVerifyError,
        paymentVerifyResponse,
      ];
}

