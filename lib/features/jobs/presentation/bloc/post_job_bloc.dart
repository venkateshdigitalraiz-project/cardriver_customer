import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/cache/charges_cache.dart';
import '../../../booking/domain/entities/charges_entity.dart';
import '../../../booking/domain/usecases/get_charges_usecase.dart';
import '../../domain/usecases/post_user_job_usecase.dart';
import '../../domain/usecases/verify_job_payment_usecase.dart';
import 'post_job_event.dart';
import 'post_job_state.dart';

class PostJobBloc extends Bloc<PostJobEvent, PostJobState> {
  final PostUserJobUseCase postUserJobUseCase;
  final VerifyJobPaymentUseCase verifyJobPaymentUseCase;
  final GetChargesUseCase? getChargesUseCase;
  StreamSubscription<ChargesEntity>? _chargesChangedSubscription;

  PostJobBloc({
    required this.postUserJobUseCase,
    VerifyJobPaymentUseCase? verifyJobPaymentUseCase,
    this.getChargesUseCase,
  }) : verifyJobPaymentUseCase =
           verifyJobPaymentUseCase ??
           VerifyJobPaymentUseCase(postUserJobUseCase.repository),
       super(
        PostJobState(
          permanentJobs:
              ChargesCache.instance.charges?.permanentJobs ?? const [],
          jobPostingFee:
              ChargesCache
                  .instance
                  .charges
                  ?.chargesLimits
                  .jobPostingConfig
                  .postingFee ??
              0.0,
        ),
      ) {
    on<LoadJobChargesEvent>(_onLoadJobCharges);
    on<JobChargesUpdatedFromCacheEvent>((event, emit) {
      final charges = event.charges is ChargesEntity
          ? event.charges as ChargesEntity
          : ChargesCache.instance.charges;
      if (charges != null) {
        emit(
          state.copyWith(
            isLoadingCharges: false,
            permanentJobs: charges.permanentJobs,
            jobPostingFee: charges.chargesLimits.jobPostingConfig.postingFee,
          ),
        );
      }
    });
    on<SubmitJobPostEvent>(_onSubmitJobPost);
    on<ResetJobPostEvent>(_onResetJobPost);
    on<VerifyJobPaymentEvent>(_onVerifyJobPayment);
    on<ResetJobPaymentVerificationEvent>(_onResetJobPaymentVerification);

    _chargesChangedSubscription = ChargesCache.instance.onChargesChanged.listen(
      (charges) {
        if (!isClosed) {
          add(JobChargesUpdatedFromCacheEvent(charges));
        }
      },
    );
  }

  @override
  Future<void> close() {
    _chargesChangedSubscription?.cancel();
    return super.close();
  }

  Future<void> _onLoadJobCharges(
    LoadJobChargesEvent event,
    Emitter<PostJobState> emit,
  ) async {
    if (getChargesUseCase == null) return;
    emit(state.copyWith(isLoadingCharges: true));
    try {
      final charges = await getChargesUseCase!(forceRefresh: true);
      emit(
        state.copyWith(
          isLoadingCharges: false,
          permanentJobs: charges.permanentJobs,
          jobPostingFee: charges.chargesLimits.jobPostingConfig.postingFee,
        ),
      );
    } catch (e) {
      emit(state.copyWith(isLoadingCharges: false, permanentJobs: const []));
    }
  }

  Future<void> _onSubmitJobPost(
    SubmitJobPostEvent event,
    Emitter<PostJobState> emit,
  ) async {
    emit(
      state.copyWith(
        status: PostJobStatus.loading,
        clearError: true,
        clearResponse: true,
      ),
    );

    try {
      final response = await postUserJobUseCase(event.request);
      if (response.success) {
        emit(state.copyWith(status: PostJobStatus.success, response: response));
      } else {
        emit(
          state.copyWith(
            status: PostJobStatus.failure,
            errorMessage: response.message.isNotEmpty
                ? response.message
                : 'Failed to post job. Please try again.',
          ),
        );
      }
    } catch (e) {
      emit(
        state.copyWith(
          status: PostJobStatus.failure,
          errorMessage: e.toString().replaceAll('Exception: ', ''),
        ),
      );
    }
  }

  void _onResetJobPost(ResetJobPostEvent event, Emitter<PostJobState> emit) {
    emit(
      PostJobState(
        permanentJobs: state.permanentJobs,
        jobPostingFee: state.jobPostingFee,
      ),
    );
  }

  Future<void> _onVerifyJobPayment(
    VerifyJobPaymentEvent event,
    Emitter<PostJobState> emit,
  ) async {
    emit(
      state.copyWith(
        isVerifyingPayment: true,
        paymentVerified: false,
        clearPaymentVerifyError: true,
      ),
    );

    try {
      final result = await verifyJobPaymentUseCase(
        VerifyJobPaymentParams(
          jobId: event.jobId,
          razorpayOrderId: event.razorpayOrderId,
          razorpayPaymentId: event.razorpayPaymentId,
          razorpaySignature: event.razorpaySignature,
        ),
      );
      emit(
        state.copyWith(
          isVerifyingPayment: false,
          paymentVerified: true,
          paymentVerifyResponse: result,
        ),
      );
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      emit(
        state.copyWith(
          isVerifyingPayment: false,
          paymentVerified: false,
          paymentVerifyError: msg,
        ),
      );
    }
  }

  void _onResetJobPaymentVerification(
    ResetJobPaymentVerificationEvent event,
    Emitter<PostJobState> emit,
  ) {
    emit(
      state.copyWith(
        isVerifyingPayment: false,
        paymentVerified: false,
        clearPaymentVerifyError: true,
        clearPaymentVerifyResponse: true,
      ),
    );
  }
}
