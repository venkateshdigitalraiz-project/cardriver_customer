import 'package:equatable/equatable.dart';
import '../../../domain/entities/stopover_entity.dart';

abstract class BookingFlowEvent extends Equatable {
  const BookingFlowEvent();

  @override
  List<Object?> get props => [];
}

class NextStepEvent extends BookingFlowEvent {}

class PreviousStepEvent extends BookingFlowEvent {}

class UpdateLocationVehicleEvent extends BookingFlowEvent {
  final String? pickupAddress;
  final double? pickupLat;
  final double? pickupLng;
  final String? dropAddress;
  final double? dropLat;
  final double? dropLng;
  final String? carType;
  final String? transmission;
  final String? vehicleCategory;

  const UpdateLocationVehicleEvent({
    this.pickupAddress,
    this.pickupLat,
    this.pickupLng,
    this.dropAddress,
    this.dropLat,
    this.dropLng,
    this.carType,
    this.transmission,
    this.vehicleCategory,
  });

  @override
  List<Object?> get props => [
    pickupAddress,
    pickupLat,
    pickupLng,
    dropAddress,
    dropLat,
    dropLng,
    carType,
    transmission,
    vehicleCategory,
  ];
}

class ClearLocationEvent extends BookingFlowEvent {
  const ClearLocationEvent();
}

class UpdateScheduleEvent extends BookingFlowEvent {
  final DateTime date;
  final int hour;
  final int minute;

  const UpdateScheduleEvent({
    required this.date,
    required this.hour,
    required this.minute,
  });

  @override
  List<Object?> get props => [date, hour, minute];
}

class UpdateDurationEvent extends BookingFlowEvent {
  final int durationHours;

  const UpdateDurationEvent(this.durationHours);

  @override
  List<Object?> get props => [durationHours];
}

class SubmitBookingEvent extends BookingFlowEvent {
  const SubmitBookingEvent();
}

class VerifyBookingPaymentEvent extends BookingFlowEvent {
  final String bookingId;
  final String razorpayOrderId;
  final String razorpayPaymentId;
  final String razorpaySignature;

  const VerifyBookingPaymentEvent({
    required this.bookingId,
    required this.razorpayOrderId,
    required this.razorpayPaymentId,
    required this.razorpaySignature,
  });

  @override
  List<Object?> get props => [
    bookingId,
    razorpayOrderId,
    razorpayPaymentId,
    razorpaySignature,
  ];
}

class UpdateTripTypeEvent extends BookingFlowEvent {
  final bool isOutstation;
  final String tripType;

  const UpdateTripTypeEvent({
    required this.isOutstation,
    required this.tripType,
  });

  @override
  List<Object?> get props => [isOutstation, tripType];
}

class FetchChargesEvent extends BookingFlowEvent {
  final bool forceRefresh;

  const FetchChargesEvent({this.forceRefresh = false});

  @override
  List<Object?> get props => [forceRefresh];
}

class ChargesUpdatedFromCacheEvent extends BookingFlowEvent {
  final dynamic charges;

  const ChargesUpdatedFromCacheEvent(this.charges);

  @override
  List<Object?> get props => [charges];
}

class UpdateRapidoChargesEvent extends BookingFlowEvent {
  final bool includeRapidoCharges;

  const UpdateRapidoChargesEvent(this.includeRapidoCharges);

  @override
  List<Object?> get props => [includeRapidoCharges];
}

class UpdateOutstationReturnModeEvent extends BookingFlowEvent {
  final String mode; // 'bus' or 'train'

  const UpdateOutstationReturnModeEvent(this.mode);

  @override
  List<Object?> get props => [mode];
}

class UpdateReturnVehiclesEvent extends BookingFlowEvent {
  final List<String> returnVehicles;

  const UpdateReturnVehiclesEvent(this.returnVehicles);

  @override
  List<Object?> get props => [returnVehicles];
}

class ToggleReturnVehicleEvent extends BookingFlowEvent {
  final String vehicle;

  const ToggleReturnVehicleEvent(this.vehicle);

  @override
  List<Object?> get props => [vehicle];
}

class ToggleOutstationRoundTripNoteEvent extends BookingFlowEvent {
  final bool? isSelected;

  const ToggleOutstationRoundTripNoteEvent([this.isSelected]);

  @override
  List<Object?> get props => [isSelected];
}

class UpdateStopoversEvent extends BookingFlowEvent {
  final List<StopoverEntity> stopovers;
  final String? pickupAddress;
  final double? pickupLat;
  final double? pickupLng;
  final String? dropAddress;
  final double? dropLat;
  final double? dropLng;

  const UpdateStopoversEvent({
    required this.stopovers,
    this.pickupAddress,
    this.pickupLat,
    this.pickupLng,
    this.dropAddress,
    this.dropLat,
    this.dropLng,
  });

  @override
  List<Object?> get props => [
    stopovers,
    pickupAddress,
    pickupLat,
    pickupLng,
    dropAddress,
    dropLat,
    dropLng,
  ];
}

class UpdatePaymentMethodEvent extends BookingFlowEvent {
  final String paymentMethod;

  const UpdatePaymentMethodEvent(this.paymentMethod);

  @override
  List<Object?> get props => [paymentMethod];
}
