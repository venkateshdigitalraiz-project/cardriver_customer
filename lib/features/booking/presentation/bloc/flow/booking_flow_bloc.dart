import 'dart:async';
import 'package:cardriver_customer/features/booking/domain/usecases/submit_booking_usecase.dart';
import 'package:cardriver_customer/features/booking/domain/usecases/get_charges_usecase.dart';
import 'package:cardriver_customer/features/booking/domain/usecases/calculate_fare_usecase.dart';
import 'package:cardriver_customer/features/booking/domain/usecases/verify_booking_payment_usecase.dart';
import '../../../../../core/cache/charges_cache.dart';
import '../../../data/datasources/stopover_local_datasource.dart';
import '../../../data/models/stopover_model.dart';
import 'package:cardriver_customer/features/booking/domain/entities/booking_fare_result.dart';
import 'package:cardriver_customer/features/booking/domain/entities/booking_request_entity.dart';
import 'package:cardriver_customer/features/booking/domain/entities/charges_entity.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'booking_flow_event.dart';
import 'booking_flow_state.dart';

class BookingFlowBloc extends Bloc<BookingFlowEvent, BookingFlowState> {
  // We have 4 steps (0 to 3) in the wizard
  static const int _maxSteps = 3;

  final SubmitBookingUseCase submitBookingUseCase;
  final GetChargesUseCase getChargesUseCase;
  final CalculateFareUseCase calculateFareUseCase;
  final VerifyBookingPaymentUseCase verifyBookingPaymentUseCase;
  StreamSubscription<ChargesEntity>? _chargesChangedSubscription;

  BookingFlowBloc({
    required this.submitBookingUseCase,
    required this.getChargesUseCase,
    required this.calculateFareUseCase,
    VerifyBookingPaymentUseCase? verifyBookingPaymentUseCase,
  }) : verifyBookingPaymentUseCase =
           verifyBookingPaymentUseCase ??
           VerifyBookingPaymentUseCase(submitBookingUseCase.repository),
       super(BookingFlowState(charges: ChargesCache.instance.charges)) {
    on<NextStepEvent>(_onNextStep);
    on<PreviousStepEvent>(_onPreviousStep);
    on<UpdateLocationVehicleEvent>(_onUpdateLocationVehicle);
    on<UpdateScheduleEvent>(_onUpdateSchedule);
    on<UpdateDurationEvent>(_onUpdateDuration);
    on<FetchChargesEvent>(_onFetchCharges);
    on<ChargesUpdatedFromCacheEvent>(_onChargesUpdatedFromCache);
    on<SubmitBookingEvent>(_onSubmitBooking);
    on<VerifyBookingPaymentEvent>(_onVerifyBookingPayment);
    on<UpdateTripTypeEvent>(_onUpdateTripType);
    on<ClearLocationEvent>(_onClearLocation);
    on<UpdateRapidoChargesEvent>(_onUpdateRapidoCharges);
    on<UpdateOutstationReturnModeEvent>(_onUpdateOutstationReturnMode);
    on<UpdateReturnVehiclesEvent>(_onUpdateReturnVehicles);
    on<ToggleReturnVehicleEvent>(_onToggleReturnVehicle);
    on<ToggleOutstationRoundTripNoteEvent>(_onToggleOutstationRoundTripNote);
    on<UpdateStopoversEvent>(_onUpdateStopovers);
    on<UpdatePaymentMethodEvent>(_onUpdatePaymentMethod);

    _chargesChangedSubscription = ChargesCache.instance.onChargesChanged.listen(
      (charges) {
        if (!isClosed) {
          add(ChargesUpdatedFromCacheEvent(charges));
        }
      },
    );
  }

  @override
  Future<void> close() {
    _chargesChangedSubscription?.cancel();
    StopoverLocalDataSource().clearStopovers();
    return super.close();
  }

  BookingFareResult _calculateFare({
    required BookingRequestEntity request,
    required ChargesEntity? charges,
  }) {
    final effectiveCharges = charges ?? const ChargesEntity();
    final now = DateTime.now();
    return calculateFareUseCase.calculateDynamicFare(
      charges: effectiveCharges,
      isOutstation: request.isOutstation,
      tripType: request.tripType,
      durationHours: request.durationHours,
      startDate: request.scheduleDate,
      startHour: request.scheduleHour ?? now.hour,
      startMinute: request.scheduleMinute ?? now.minute,
    );
  }

  void _onClearLocation(
    ClearLocationEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    StopoverLocalDataSource().clearStopovers();
    emit(state.copyWith(request: state.request.clearLocations()));
  }

  void _onUpdateRapidoCharges(
    UpdateRapidoChargesEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    emit(
      state.copyWith(
        request: state.request.copyWith(
          includeRapidoCharges: event.includeRapidoCharges,
        ),
      ),
    );
  }

  void _onUpdateOutstationReturnMode(
    UpdateOutstationReturnModeEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    emit(
      state.copyWith(
        request: state.request.copyWith(outstationReturnMode: event.mode),
      ),
    );
  }

  void _onUpdateReturnVehicles(
    UpdateReturnVehiclesEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    emit(
      state.copyWith(
        request: state.request.copyWith(
          returnVehicles: event.returnVehicles,
          driverReturnOption: event.returnVehicles.isNotEmpty
              ? event.returnVehicles.first
              : null,
        ),
      ),
    );
  }

  void _onToggleReturnVehicle(
    ToggleReturnVehicleEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    final current = List<String>.from(state.request.returnVehicles);
    String? selectedOption;
    if (current.contains(event.vehicle)) {
      current.remove(event.vehicle);
      selectedOption = current.isNotEmpty ? current.first : null;
    } else {
      // Single select: clear any previous selection and select only the new vehicle
      current.clear();
      current.add(event.vehicle);
      selectedOption = event.vehicle;
    }
    emit(
      state.copyWith(
        request: state.request.copyWith(
          returnVehicles: current,
          driverReturnOption: selectedOption,
        ),
      ),
    );
  }

  void _onToggleOutstationRoundTripNote(
    ToggleOutstationRoundTripNoteEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    final bool newSelected =
        event.isSelected ?? !state.request.outstationNoteSelected;
    final noteText =
        state.charges?.outstation.roundTrip.note ??
        ChargesCache.instance.charges?.outstation.roundTrip.note ??
        '';

    final currentVehicles = List<String>.from(state.request.returnVehicles);
    if (newSelected) {
      if (noteText.isNotEmpty && !currentVehicles.contains(noteText)) {
        currentVehicles.add(noteText);
      }
    } else {
      currentVehicles.remove(noteText);
    }

    emit(
      state.copyWith(
        request: state.request.copyWith(
          outstationNoteSelected: newSelected,
          packageNote: newSelected && noteText.isNotEmpty ? noteText : null,
          returnVehicles: currentVehicles,
          driverReturnOption: newSelected && noteText.isNotEmpty
              ? noteText
              : null,
        ),
      ),
    );
  }

  void _onNextStep(NextStepEvent event, Emitter<BookingFlowState> emit) {
    if (state.currentStep < _maxSteps) {
      emit(state.copyWith(currentStep: state.currentStep + 1));
    }
  }

  void _onPreviousStep(
    PreviousStepEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    if (state.currentStep > 0) {
      emit(state.copyWith(currentStep: state.currentStep - 1));
    }
  }

  void _onUpdateLocationVehicle(
    UpdateLocationVehicleEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    final updatedRequest = state.request.copyWith(
      pickupAddress: event.pickupAddress,
      pickupLat: event.pickupLat,
      pickupLng: event.pickupLng,
      dropAddress: event.dropAddress,
      dropLat: event.dropLat,
      dropLng: event.dropLng,
      carType: event.carType,
      transmission: event.transmission,
      vehicleCategory: event.vehicleCategory,
    );
    emit(state.copyWith(request: updatedRequest));
  }

  void _onUpdateStopovers(
    UpdateStopoversEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    final updatedRequest = state.request.copyWith(
      stopovers: event.stopovers,
      pickupAddress: event.pickupAddress,
      pickupLat: event.pickupLat,
      pickupLng: event.pickupLng,
      dropAddress: event.dropAddress,
      dropLat: event.dropLat,
      dropLng: event.dropLng,
    );
    emit(state.copyWith(request: updatedRequest));
  }

  Future<void> _onUpdateSchedule(
    UpdateScheduleEvent event,
    Emitter<BookingFlowState> emit,
  ) async {
    var updatedRequest = state.request.copyWith(
      scheduleDate: event.date,
      scheduleHour: event.hour,
      scheduleMinute: event.minute,
    );
    final fareResult = _calculateFare(
      request: updatedRequest,
      charges: state.charges,
    );
    updatedRequest = updatedRequest.copyWith(
      estimatedFare: fareResult.customerFare,
    );
    emit(
      state.copyWith(
        request: updatedRequest,
        driverEarnings: fareResult.driverEarnings,
      ),
    );

    if (state.charges == null) {
      try {
        final charges = await getChargesUseCase();
        final updatedFare = _calculateFare(
          request: updatedRequest,
          charges: charges,
        );
        emit(
          state.copyWith(
            request: updatedRequest.copyWith(
              estimatedFare: updatedFare.customerFare,
            ),
            driverEarnings: updatedFare.driverEarnings,
            charges: charges,
            isLoadingCharges: false,
          ),
        );
      } catch (_) {}
    }
  }

  Future<void> _onUpdateDuration(
    UpdateDurationEvent event,
    Emitter<BookingFlowState> emit,
  ) async {
    var updatedRequest = state.request.copyWith(
      durationHours: event.durationHours,
    );
    final currentFare = _calculateFare(
      request: updatedRequest,
      charges: state.charges,
    );
    updatedRequest = updatedRequest.copyWith(
      estimatedFare: currentFare.customerFare,
    );

    emit(
      state.copyWith(
        request: updatedRequest,
        driverEarnings: currentFare.driverEarnings,
        isLoadingCharges: state.charges == null,
      ),
    );

    if (state.charges == null) {
      try {
        final charges = await getChargesUseCase();
        final fareResult = _calculateFare(
          request: updatedRequest,
          charges: charges,
        );
        emit(
          state.copyWith(
            request: updatedRequest.copyWith(
              estimatedFare: fareResult.customerFare,
            ),
            driverEarnings: fareResult.driverEarnings,
            charges: charges,
            isLoadingCharges: false,
          ),
        );
      } catch (_) {
        emit(state.copyWith(isLoadingCharges: false));
      }
    }
  }

  Future<void> _onFetchCharges(
    FetchChargesEvent event,
    Emitter<BookingFlowState> emit,
  ) async {
    emit(state.copyWith(isLoadingCharges: true));
    try {
      final charges = await getChargesUseCase(
        forceRefresh: event.forceRefresh,
      );
      final fareResult = _calculateFare(
        request: state.request,
        charges: charges,
      );
      emit(
        state.copyWith(
          request: state.request.copyWith(
            estimatedFare: fareResult.customerFare,
          ),
          driverEarnings: fareResult.driverEarnings,
          charges: charges,
          isLoadingCharges: false,
        ),
      );
    } catch (_) {
      final fallbackCharges = state.charges ?? const ChargesEntity();
      final fareResult = _calculateFare(
        request: state.request,
        charges: fallbackCharges,
      );
      emit(
        state.copyWith(
          request: state.request.copyWith(
            estimatedFare: fareResult.customerFare,
          ),
          driverEarnings: fareResult.driverEarnings,
          charges: fallbackCharges,
          isLoadingCharges: false,
        ),
      );
    }
  }

  void _onChargesUpdatedFromCache(
    ChargesUpdatedFromCacheEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    final charges = event.charges is ChargesEntity
        ? event.charges as ChargesEntity
        : ChargesCache.instance.charges;
    if (charges == null) return;

    final fareResult = _calculateFare(
      request: state.request,
      charges: charges,
    );
    emit(
      state.copyWith(
        request: state.request.copyWith(
          estimatedFare: fareResult.customerFare,
        ),
        driverEarnings: fareResult.driverEarnings,
        charges: charges,
      ),
    );
  }

  Future<void> _onSubmitBooking(
    SubmitBookingEvent event,
    Emitter<BookingFlowState> emit,
  ) async {
    // Prevent duplicate processing if already submitting
    if (state.status == BookingFlowStatus.submitting) {
      return;
    }

    final request = state.request;

    // Validation
    if (request.pickupAddress == null || request.pickupAddress!.isEmpty) {
      emit(
        state.copyWith(
          status: BookingFlowStatus.error,
          errorMessage: 'Pickup location is required.',
        ),
      );
      return;
    }
    if (request.scheduleDate == null ||
        request.scheduleHour == null ||
        request.scheduleMinute == null) {
      emit(
        state.copyWith(
          status: BookingFlowStatus.error,
          errorMessage: 'Pickup date and time are required.',
        ),
      );
      return;
    }
    if (request.isOutstation) {
      if (request.dropAddress == null || request.dropAddress!.isEmpty) {
        emit(
          state.copyWith(
            status: BookingFlowStatus.error,
            errorMessage: 'Destination is required for Outstation.',
          ),
        );
        return;
      }
      final bool isRoundTrip =
          request.tripType.toLowerCase().contains('round');
      if (isRoundTrip) {
        final charges = state.charges ?? ChargesCache.instance.charges;
        final String noteText =
            charges?.outstation.roundTrip.note.trim() ?? '';
        if (noteText.isNotEmpty && !request.outstationNoteSelected) {
          emit(
            state.copyWith(
              status: BookingFlowStatus.error,
              errorMessage:
                  'Please select the trip inclusions checkbox before confirming your booking.',
            ),
          );
          return;
        }
      }
    }

    emit(
      state.copyWith(status: BookingFlowStatus.submitting, errorMessage: null),
    );

    try {
      // Build the payload mapping
      final bool isOutstation = request.isOutstation;
      // Always enforce lowercase serviceType to match API enum schema ('local' | 'outstation')
      final String serviceType = isOutstation ? 'outstation' : 'local';
      final String tripType = request.tripType.toLowerCase().contains('round')
          ? 'round_trip'
          : 'one_way';

      final String packageNote = (request.packageNote != null &&
              request.packageNote!.trim().isNotEmpty)
          ? request.packageNote!.trim()
          : (state.charges?.outstation.roundTrip.note.trim() ??
              ChargesCache.instance.charges?.outstation.roundTrip.note.trim() ??
              '');

      // Construct UTC ISO timestamp string ending with 'Z'
      // Converts user's selected local date and time (IST) to UTC ISO 8601 representation
      final dt = request.scheduleDate!;
      final localScheduledTime = DateTime(
        dt.year,
        dt.month,
        dt.day,
        request.scheduleHour ?? 0,
        request.scheduleMinute ?? 0,
      );
      final String scheduledStartTimeUtc = localScheduledTime
          .toUtc()
          .toIso8601String();

      final int duration = request.durationHours > 0
          ? request.durationHours
          : 1;

      final String apiPaymentMethod =
          request.paymentMethod.toLowerCase() == 'razorpay' ||
                  request.paymentMethod.toLowerCase() == 'online'
              ? 'online'
              : 'cash';

      final activeCharges = state.charges ?? ChargesCache.instance.charges;
      final fareCalc = _calculateFare(
        request: request,
        charges: activeCharges,
      );
      final double baseAmount =
          (request.estimatedFare != null && request.estimatedFare! > 0)
              ? request.estimatedFare!
              : fareCalc.customerFare;
      final double driverFee = fareCalc.driverEarnings;
      final taxConfig = activeCharges?.chargesLimits.taxConfig;
      final bool gstEnabled = taxConfig?.driverBookingGstEnabled ?? false;
      final double gstPct = gstEnabled
          ? (taxConfig?.driverBookingGstPercentage ?? 0.0)
          : 0.0;
      final double taxAmount = gstEnabled ? baseAmount * (gstPct / 100.0) : 0.0;
      final double mainPrice = baseAmount + taxAmount;
      final outstationCharge = tripType == 'one_way'
          ? activeCharges?.outstation.oneWay
          : activeCharges?.outstation.roundTrip;
      final double rawDiscountPct = outstationCharge?.discountPercentage ?? 0.0;
      final bool showOutstationDiscount =
          isOutstation && duration > 1 && rawDiscountPct > 0;
      final double discountAmount = showOutstationDiscount
          ? (mainPrice * (rawDiscountPct / 100.0)).clamp(0.0, mainPrice)
          : 0.0;
      final double totalAmount = (mainPrice - discountAmount).clamp(
        0.0,
        mainPrice,
      );

      final Map<String, dynamic> payload = {
        "serviceType": serviceType,
        "tripType": tripType,
        "paymentMethod": apiPaymentMethod,
        if (baseAmount > 0) "baseAmount": baseAmount.round(),
        if (driverFee > 0) "driverFee": driverFee.round(),
        if (taxAmount > 0) "taxAmount": double.parse(taxAmount.toStringAsFixed(2)),
        if (discountAmount > 0)
          "discountAmount": double.parse(discountAmount.toStringAsFixed(2)),
        if (totalAmount > 0) "totalAmount": totalAmount.round(),
        "scheduledStartTime": scheduledStartTimeUtc,
        if (isOutstation) ...{
          "durationDays": duration,
          "durationHours": duration * 24,
          if (tripType == 'round_trip') ...{
            "returnDate": DateTime(
              dt.year,
              dt.month,
              dt.day + duration,
              request.scheduleHour ?? 0,
              request.scheduleMinute ?? 0,
            ).toUtc().toIso8601String(),
            if (packageNote.isNotEmpty) "packageNote": packageNote,
          },
        } else ...{
          "durationHours": duration,
        },
        "pickupLocation": {
          "address": request.pickupAddress,
          "location": {
            "type": "Point",
            "coordinates": [
              request.pickupLng ?? 77.209,
              request.pickupLat ?? 28.6139,
            ],
          },
        },
        if (request.dropAddress != null && request.dropAddress!.isNotEmpty)
          "dropLocation": {
            "address": request.dropAddress,
            "location": {
              "type": "Point",
              "coordinates": [
                request.dropLng ?? 77.219,
                request.dropLat ?? 28.6239,
              ],
            },
          },
        if (request.stopovers.isNotEmpty)
          "stopovers": request.stopovers
              .map((stopover) => StopoverModel.fromEntity(stopover).toApiJson())
              .toList(),
        "vehicleType": request.vehicleCategory.toLowerCase(),
        "transmission": request.transmission.toLowerCase(),
        if (request.driverReturnOption != null &&
            request.driverReturnOption!.isNotEmpty)
          "driverReturnOption": request.driverReturnOption
        else if (request.returnVehicles.isNotEmpty)
          "driverReturnOption": request.returnVehicles.first,
      };

      final response = await submitBookingUseCase(payload);
      await StopoverLocalDataSource().clearStopovers();

      // Keep estimatedFare as base fare (before GST) so the UI does not double-add GST
      double? finalFare = baseAmount > 0 ? baseAmount : request.estimatedFare;
      if (finalFare == null || finalFare <= 0) {
        final bookingData = response['booking'] ?? response['data'];
        if (bookingData is Map<String, dynamic>) {
          final serverBase = bookingData['baseAmount'];
          if (serverBase is num && serverBase > 0) {
            finalFare = serverBase.toDouble();
          }
        }
      }

      emit(
        state.copyWith(
          status: BookingFlowStatus.success,
          bookingResponse: response,
          request: request.copyWith(estimatedFare: finalFare),
        ),
      );
    } catch (e) {
      final msg = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('ServerFailure: ', '')
          .replaceFirst('Failure: ', '');
      emit(state.copyWith(status: BookingFlowStatus.error, errorMessage: msg));
    }
  }

  Future<void> _onVerifyBookingPayment(
    VerifyBookingPaymentEvent event,
    Emitter<BookingFlowState> emit,
  ) async {
    emit(state.copyWith(status: BookingFlowStatus.verifyingPayment));
    try {
      final response = await verifyBookingPaymentUseCase(
        VerifyBookingPaymentParams(
          bookingId: event.bookingId,
          razorpayOrderId: event.razorpayOrderId,
          razorpayPaymentId: event.razorpayPaymentId,
          razorpaySignature: event.razorpaySignature,
        ),
      );
      emit(
        state.copyWith(
          status: BookingFlowStatus.paymentVerified,
          bookingResponse: response,
        ),
      );
    } catch (e) {
      final msg = e
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('ServerFailure: ', '')
          .replaceFirst('Failure: ', '');
      emit(
        state.copyWith(
          status: BookingFlowStatus.paymentVerifyError,
          errorMessage: msg,
        ),
      );
    }
  }

  Future<void> _onUpdateTripType(
    UpdateTripTypeEvent event,
    Emitter<BookingFlowState> emit,
  ) async {
    final bool isSwitchingService =
        event.isOutstation != state.request.isOutstation;
    final bool isSwitchingJourney = event.tripType != state.request.tripType;

    int newDuration = state.request.durationHours;
    if (isSwitchingService) {
      if (event.isOutstation) {
        newDuration = 1; // 1 Day default for outstation
      } else {
        newDuration = event.tripType.toLowerCase().contains('round') ? 4 : 3;
      }
    } else if (isSwitchingJourney && !event.isOutstation) {
      // Switching between One Way and Round Trip within Local
      if (event.tripType.toLowerCase().contains('round')) {
        if (newDuration < 4) {
          newDuration = 4;
        }
      } else {
        if (newDuration == 4 || newDuration < 3) {
          newDuration = 3;
        }
      }
    } else if (!event.isOutstation) {
      if (event.tripType.toLowerCase().contains('round')) {
        if (newDuration < 4) {
          newDuration = 4;
        }
      } else {
        if (newDuration < 3) {
          newDuration = 3;
        }
      }
    }

    final bool willBeLocalOneWay =
        !event.isOutstation &&
        (event.tripType.toLowerCase().contains('one') ||
            !event.tripType.toLowerCase().contains('round'));

    var updatedRequest = state.request.copyWith(
      isOutstation: event.isOutstation,
      tripType: event.tripType,
      durationHours: newDuration,
      includeRapidoCharges:
          willBeLocalOneWay && state.request.includeRapidoCharges,
      returnVehicles: const [],
      driverReturnOption: null,
    );

    final fareResult = _calculateFare(
      request: updatedRequest,
      charges: state.charges,
    );
    updatedRequest = updatedRequest.copyWith(
      estimatedFare: fareResult.customerFare,
    );

    emit(
      state.copyWith(
        request: updatedRequest,
        driverEarnings: fareResult.driverEarnings,
      ),
    );

    if (state.charges == null) {
      try {
        final charges = await getChargesUseCase();
        final updatedFare = _calculateFare(
          request: updatedRequest,
          charges: charges,
        );
        emit(
          state.copyWith(
            request: updatedRequest.copyWith(
              estimatedFare: updatedFare.customerFare,
            ),
            driverEarnings: updatedFare.driverEarnings,
            charges: charges,
            isLoadingCharges: false,
          ),
        );
      } catch (_) {}
    }
  }

  void _onUpdatePaymentMethod(
    UpdatePaymentMethodEvent event,
    Emitter<BookingFlowState> emit,
  ) {
    emit(
      state.copyWith(
        request: state.request.copyWith(paymentMethod: event.paymentMethod),
      ),
    );
  }
}
