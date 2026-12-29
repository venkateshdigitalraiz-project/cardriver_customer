import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/datasources/home_remote_datasource.dart';
import '../../data/repositories/home_repository_impl.dart';
import '../../domain/usecases/add_valet_event_booking_usecase.dart';
import '../../domain/usecases/get_home_data_usecase.dart';
import '../../domain/usecases/post_driver_job_usecase.dart';
import '../../domain/usecases/verify_valet_payment_usecase.dart';
import '../../../profile/domain/usecases/open_whatsapp_helpline_usecase.dart';
import 'home_event.dart';
import 'home_state.dart';

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  final AddValetEventBookingUseCase addValetEventBookingUseCase;
  final VerifyValetPaymentUseCase verifyValetPaymentUseCase;
  final PostDriverJobUseCase postDriverJobUseCase;
  final GetHomeDataUseCase getHomeDataUseCase;
  final OpenWhatsAppHelplineUseCase openWhatsAppHelplineUseCase;

  HomeBloc({
    AddValetEventBookingUseCase? addValetEventBookingUseCase,
    VerifyValetPaymentUseCase? verifyValetPaymentUseCase,
    PostDriverJobUseCase? postDriverJobUseCase,
    GetHomeDataUseCase? getHomeDataUseCase,
    OpenWhatsAppHelplineUseCase? openWhatsAppHelplineUseCase,
  })  : addValetEventBookingUseCase = addValetEventBookingUseCase ??
            AddValetEventBookingUseCase(
              HomeRepositoryImpl(
                remoteDataSource: HomeRemoteDataSourceImpl(),
              ),
            ),
        verifyValetPaymentUseCase = verifyValetPaymentUseCase ??
            VerifyValetPaymentUseCase(
              HomeRepositoryImpl(
                remoteDataSource: HomeRemoteDataSourceImpl(),
              ),
            ),
        postDriverJobUseCase = postDriverJobUseCase ??
            PostDriverJobUseCase(
              HomeRepositoryImpl(
                remoteDataSource: HomeRemoteDataSourceImpl(),
              ),
            ),
        getHomeDataUseCase = getHomeDataUseCase ??
            GetHomeDataUseCase(
              HomeRepositoryImpl(
                remoteDataSource: HomeRemoteDataSourceImpl(),
              ),
            ),
        openWhatsAppHelplineUseCase =
            openWhatsAppHelplineUseCase ?? OpenWhatsAppHelplineUseCase(),
        super(const HomeInitial(currentBannerIndex: 0)) {
    on<BannerPageChanged>((event, emit) {
      emit(state.copyWith(currentBannerIndex: event.index));
    });

    on<SubmitValetEventBooking>(_onSubmitValetEventBooking);
    on<ResetValetBookingSubmission>(_onResetValetBookingSubmission);
    on<VerifyValetPaymentEvent>(_onVerifyValetPayment);
    on<ResetValetPaymentVerificationEvent>(_onResetValetPaymentVerification);
    on<SubmitDriverJobEvent>(_onSubmitDriverJob);
    on<ResetDriverJobSubmissionEvent>(_onResetDriverJobSubmission);
    on<LoadHomeDataRequested>(_onLoadHomeDataRequested);
    on<OpenWhatsAppSupportEvent>(_onOpenWhatsAppSupport);
  }

  Future<void> _onOpenWhatsAppSupport(
    OpenWhatsAppSupportEvent event,
    Emitter<HomeState> emit,
  ) async {
    try {
      await openWhatsAppHelplineUseCase.execute(message: event.message);
    } catch (e) {
      debugPrint('❌ [HomeBloc] Error opening WhatsApp helpline: $e');
    }
  }

  Future<void> _onLoadHomeDataRequested(
    LoadHomeDataRequested event,
    Emitter<HomeState> emit,
  ) async {
    debugPrint('🚀 [HomeBloc] LoadHomeDataRequested received -> Fetching home banners...');
    emit(state.copyWith(isLoadingHomeData: true, clearHomeError: true));

    try {
      final homeData = await getHomeDataUseCase();
      debugPrint('✅ [HomeBloc] Home data loaded: ${homeData.heroBanners.length} hero, ${homeData.middleBanners.length} middle banners');
      emit(state.copyWith(
        isLoadingHomeData: false,
        heroBanners: homeData.heroBanners,
        middleBanners: homeData.middleBanners,
      ));
    } catch (e) {
      debugPrint('❌ [HomeBloc] Error loading home data: $e');
      emit(state.copyWith(
        isLoadingHomeData: false,
        homeDataErrorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onSubmitValetEventBooking(
    SubmitValetEventBooking event,
    Emitter<HomeState> emit,
  ) async {
    emit(state.copyWith(
      isSubmittingValet: true,
      valetSubmitSuccess: false,
      clearError: true,
    ));

    try {
      final result = await addValetEventBookingUseCase(event.booking);
      emit(state.copyWith(
        isSubmittingValet: false,
        valetSubmitSuccess: true,
        valetBookingResponse: result,
      ));
    } catch (e) {
      emit(state.copyWith(
        isSubmittingValet: false,
        valetSubmitSuccess: false,
        valetErrorMessage: e.toString(),
      ));
    }
  }

  void _onResetValetBookingSubmission(
    ResetValetBookingSubmission event,
    Emitter<HomeState> emit,
  ) {
    emit(state.copyWith(
      valetSubmitSuccess: false,
      clearError: true,
      clearResponse: true,
      isVerifyingValetPayment: false,
      valetPaymentVerified: false,
      clearValetPaymentVerifyError: true,
      clearValetPaymentVerifyResponse: true,
    ));
  }

  Future<void> _onVerifyValetPayment(
    VerifyValetPaymentEvent event,
    Emitter<HomeState> emit,
  ) async {
    emit(state.copyWith(
      isVerifyingValetPayment: true,
      valetPaymentVerified: false,
      clearValetPaymentVerifyError: true,
    ));

    try {
      final result = await verifyValetPaymentUseCase(
        VerifyValetPaymentParams(
          bookingId: event.bookingId,
          razorpayOrderId: event.razorpayOrderId,
          razorpayPaymentId: event.razorpayPaymentId,
          razorpaySignature: event.razorpaySignature,
        ),
      );
      emit(state.copyWith(
        isVerifyingValetPayment: false,
        valetPaymentVerified: true,
        valetPaymentVerifyResponse: result,
      ));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(
        isVerifyingValetPayment: false,
        valetPaymentVerified: false,
        valetPaymentVerifyError: msg,
      ));
    }
  }

  void _onResetValetPaymentVerification(
    ResetValetPaymentVerificationEvent event,
    Emitter<HomeState> emit,
  ) {
    emit(state.copyWith(
      isVerifyingValetPayment: false,
      valetPaymentVerified: false,
      clearValetPaymentVerifyError: true,
      clearValetPaymentVerifyResponse: true,
    ));
  }

  Future<void> _onSubmitDriverJob(
    SubmitDriverJobEvent event,
    Emitter<HomeState> emit,
  ) async {
    debugPrint('💼 [HomeBloc] SubmitDriverJobEvent received -> Submitting job requirement...');
    emit(state.copyWith(
      isSubmittingDriverJob: true,
      driverJobSubmitSuccess: false,
      clearDriverJobError: true,
    ));

    try {
      final result = await postDriverJobUseCase(event.job);
      debugPrint('✅ [HomeBloc] Driver job submitted successfully: ${result.data?.jobId}');
      emit(state.copyWith(
        isSubmittingDriverJob: false,
        driverJobSubmitSuccess: true,
        driverJobResponse: result,
      ));
    } catch (e) {
      debugPrint('❌ [HomeBloc] Error submitting driver job: $e');
      emit(state.copyWith(
        isSubmittingDriverJob: false,
        driverJobSubmitSuccess: false,
        driverJobErrorMessage: e.toString(),
      ));
    }
  }

  void _onResetDriverJobSubmission(
    ResetDriverJobSubmissionEvent event,
    Emitter<HomeState> emit,
  ) {
    emit(state.copyWith(
      driverJobSubmitSuccess: false,
      clearDriverJobError: true,
      clearDriverJobResponse: true,
    ));
  }
}
