import 'package:equatable/equatable.dart';
import 'booking_fare_result.dart';
import '../usecases/fare_calculator.dart';

class ChargesEntity extends Equatable {
  final String id;
  final LocalChargesEntity local;
  final OutstationChargesEntity outstation;
  final List<PermanentJobChargeEntity> permanentJobs;
  final ValetParkingChargeEntity valetParking;
  final ChargesLimitsEntity chargesLimits;
  final CancellationPolicyEntity cancellationPolicy;
  final PaymentConfigEntity paymentConfig;
  final String googleMapKey;

  const ChargesEntity({
    this.id = '',
    this.local = const LocalChargesEntity(),
    this.outstation = const OutstationChargesEntity(),
    this.permanentJobs = const [],
    this.valetParking = const ValetParkingChargeEntity(),
    this.chargesLimits = const ChargesLimitsEntity(),
    this.cancellationPolicy = const CancellationPolicyEntity(),
    this.paymentConfig = const PaymentConfigEntity(),
    this.googleMapKey = '',
  });

  BookingFareResult calculateFareResult({
    required bool isOutstation,
    required String tripType,
    required int durationHours,
    DateTime? startDate,
    int? startHour,
    int? startMinute,
  }) {
    return FareCalculator.calculateBookingFareResult(
      charges: this,
      isOutstation: isOutstation,
      tripType: tripType,
      usageHours: durationHours,
      pickupDate: startDate,
      pickupHour: startHour,
      pickupMinute: startMinute,
    );
  }

  double calculateFare({
    required bool isOutstation,
    required String tripType,
    required int durationHours,
    DateTime? startDate,
    int? startHour,
    int? startMinute,
  }) {
    return FareCalculator.calculateFare(
      charges: this,
      isOutstation: isOutstation,
      tripType: tripType,
      usageHours: durationHours,
      pickupDate: startDate,
      pickupHour: startHour,
      pickupMinute: startMinute,
    );
  }

  /// Resolves the configured distanceLimit (km) for Local (one_way & round_trip).
  /// Outstation is unrestricted (returns 0.0 to preserve previous logic).
  double resolveDistanceLimitKm({
    required bool isOutstation,
    required String tripType,
    int? scheduleHour,
  }) {
    if (isOutstation) return 0.0;

    final bool isOneWay = !tripType.toLowerCase().contains('round');
    final int hour = scheduleHour ?? DateTime.now().hour;
    final trip = isOneWay ? local.oneWay : local.roundTrip;
    final morning = trip.morningHours;
    final night = trip.nightHours;

    final bool isNight = night.timeRange.trim().isNotEmpty
        ? _isHourInRange(hour, night.timeRange)
        : (morning.timeRange.trim().isNotEmpty &&
              !_isHourInRange(hour, morning.timeRange));
    final limit = isNight ? night.distanceLimit : morning.distanceLimit;
    if (limit > 0) return limit;
    return chargesLimits.localStationRadiusKm > 0
        ? chargesLimits.localStationRadiusKm
        : 0.0;
  }

  static bool _isHourInRange(int hour, String range) {
    final parts = range.split('-');
    if (parts.length != 2) return false;
    final start = int.tryParse(parts[0].split(':').first.trim());
    final end = int.tryParse(parts[1].split(':').first.trim());
    if (start == null || end == null) return false;
    if (start <= end) {
      return hour >= start && hour < end;
    }
    return hour >= start || hour < end;
  }

  @override
  List<Object?> get props => [
    id,
    local,
    outstation,
    permanentJobs,
    valetParking,
    chargesLimits,
    cancellationPolicy,
    paymentConfig,
    googleMapKey,
  ];
}

class ValetParkingChargeEntity extends Equatable {
  final int person;
  final int hours;
  final double customerPrice;
  final double driverPrice;
  final bool perSecondChargeEnabled;
  final double perSecondCharge;

  const ValetParkingChargeEntity({
    this.person = 1,
    this.hours = 6,
    this.customerPrice = 1200.0,
    this.driverPrice = 1200.0,
    this.perSecondChargeEnabled = false,
    this.perSecondCharge = 0.0,
  });

  @override
  List<Object?> get props => [
    person,
    hours,
    customerPrice,
    driverPrice,
    perSecondChargeEnabled,
    perSecondCharge,
  ];
}

class PermanentJobChargeEntity extends Equatable {
  final String id;
  final int totalHours;
  final int monthlySalary;
  final String status;
  final String createdAt;

  const PermanentJobChargeEntity({
    this.id = '',
    this.totalHours = 0,
    this.monthlySalary = 0,
    this.status = '',
    this.createdAt = '',
  });

  @override
  List<Object?> get props => [id, totalHours, monthlySalary, status, createdAt];
}

class LocalChargesEntity extends Equatable {
  final LocalTripChargesEntity oneWay;
  final LocalTripChargesEntity roundTrip;

  const LocalChargesEntity({
    this.oneWay = const LocalTripChargesEntity(),
    this.roundTrip = const LocalTripChargesEntity(),
  });

  @override
  List<Object?> get props => [oneWay, roundTrip];
}

class LocalTripChargesEntity extends Equatable {
  final TimeSlotChargeEntity morningHours;
  final TimeSlotChargeEntity nightHours;
  final List<String> returnVehicles;

  const LocalTripChargesEntity({
    this.morningHours = const TimeSlotChargeEntity(),
    this.nightHours = const TimeSlotChargeEntity(),
    this.returnVehicles = const [],
  });

  @override
  List<Object?> get props => [morningHours, nightHours, returnVehicles];
}

class TimeSlotChargeEntity extends Equatable {
  final int hours;
  final String timeRange;
  final double customerPrice;
  final double driverPrice;
  final double driverPayoutPercentage;
  final String chargeType;
  final double distanceLimit;
  final bool perSecondChargeEnabled;
  final double perSecondCharge;

  const TimeSlotChargeEntity({
    this.hours = 0,
    this.timeRange = '',
    this.customerPrice = 0.0,
    this.driverPrice = 0.0,
    this.driverPayoutPercentage = 0.0,
    this.chargeType = '',
    this.distanceLimit = 0.0,
    this.perSecondChargeEnabled = false,
    this.perSecondCharge = 0.0,
  });

  @override
  List<Object?> get props => [
    hours,
    timeRange,
    customerPrice,
    driverPrice,
    driverPayoutPercentage,
    chargeType,
    distanceLimit,
    perSecondChargeEnabled,
    perSecondCharge,
  ];
}

class OutstationChargesEntity extends Equatable {
  final OutstationTripChargeEntity oneWay;
  final OutstationTripChargeEntity roundTrip;

  const OutstationChargesEntity({
    this.oneWay = const OutstationTripChargeEntity(),
    this.roundTrip = const OutstationTripChargeEntity(),
  });

  @override
  List<Object?> get props => [oneWay, roundTrip];
}

class OutstationTripChargeEntity extends Equatable {
  final int day;
  final double customerPrice;
  final double driverPrice;
  final double driverPayoutPercentage;
  final String note;
  final double discountPercentage;
  final bool perSecondChargeEnabled;
  final double perSecondCharge;
  final TimeSlotChargeEntity morningHours;
  final TimeSlotChargeEntity nightHours;
  final List<String> returnVehicles;

  const OutstationTripChargeEntity({
    this.day = 0,
    this.customerPrice = 0.0,
    this.driverPrice = 0.0,
    this.driverPayoutPercentage = 0.0,
    this.note = '',
    this.discountPercentage = 0.0,
    this.perSecondChargeEnabled = false,
    this.perSecondCharge = 0.0,
    this.morningHours = const TimeSlotChargeEntity(),
    this.nightHours = const TimeSlotChargeEntity(),
    this.returnVehicles = const [],
  });

  @override
  List<Object?> get props => [
    day,
    customerPrice,
    driverPrice,
    driverPayoutPercentage,
    note,
    discountPercentage,
    perSecondChargeEnabled,
    perSecondCharge,
    morningHours,
    nightHours,
    returnVehicles,
  ];
}

class ChargesLimitsEntity extends Equatable {
  final String id;
  final UserReferConfigEntity userReferConfig;
  final DriverReferConfigEntity driverReferConfig;
  final RejectionConfigEntity rejectionConfig;
  final TaxConfigEntity taxConfig;
  final JobPostingConfigEntity jobPostingConfig;
  final double localStationRadiusKm;

  const ChargesLimitsEntity({
    this.id = '',
    this.userReferConfig = const UserReferConfigEntity(),
    this.driverReferConfig = const DriverReferConfigEntity(),
    this.rejectionConfig = const RejectionConfigEntity(),
    this.taxConfig = const TaxConfigEntity(),
    this.jobPostingConfig = const JobPostingConfigEntity(),
    this.localStationRadiusKm = 30.0,
  });

  @override
  List<Object?> get props => [
    id,
    userReferConfig,
    driverReferConfig,
    rejectionConfig,
    taxConfig,
    jobPostingConfig,
    localStationRadiusKm,
  ];
}

class JobPostingConfigEntity extends Equatable {
  final double postingFee;

  const JobPostingConfigEntity({this.postingFee = 0.0});

  @override
  List<Object?> get props => [postingFee];
}

class UserReferConfigEntity extends Equatable {
  final double referrerReward;
  final double refereeReward;
  final int requiredBookings;

  const UserReferConfigEntity({
    this.referrerReward = 0.0,
    this.refereeReward = 0.0,
    this.requiredBookings = 1,
  });

  @override
  List<Object?> get props => [referrerReward, refereeReward, requiredBookings];
}

class DriverReferConfigEntity extends Equatable {
  final double referrerReward;
  final double refereeReward;
  final int requiredTrips;

  const DriverReferConfigEntity({
    this.referrerReward = 0.0,
    this.refereeReward = 0.0,
    this.requiredTrips = 1,
  });

  @override
  List<Object?> get props => [referrerReward, refereeReward, requiredTrips];
}

class RejectionConfigEntity extends Equatable {
  final int rejectionLimit;
  final double deductionPercentage;

  const RejectionConfigEntity({
    this.rejectionLimit = 0,
    this.deductionPercentage = 0.0,
  });

  @override
  List<Object?> get props => [rejectionLimit, deductionPercentage];
}

class TaxConfigEntity extends Equatable {
  final bool driverBookingGstEnabled;
  final double driverBookingGstPercentage;
  final bool valetParkingGstEnabled;
  final double valetParkingGstPercentage;

  const TaxConfigEntity({
    this.driverBookingGstEnabled = true,
    this.driverBookingGstPercentage = 5.0,
    this.valetParkingGstEnabled = true,
    this.valetParkingGstPercentage = 18.0,
  });

  @override
  List<Object?> get props => [
    driverBookingGstEnabled,
    driverBookingGstPercentage,
    valetParkingGstEnabled,
    valetParkingGstPercentage,
  ];
}

class CancellationPolicyEntity extends Equatable {
  final String id;
  final CustomerCancelConfigEntity customerConfig;
  final DriverCancelConfigEntity driverConfig;
  final WaitingConfigEntity waitingConfig;

  const CancellationPolicyEntity({
    this.id = '',
    this.customerConfig = const CustomerCancelConfigEntity(),
    this.driverConfig = const DriverCancelConfigEntity(),
    this.waitingConfig = const WaitingConfigEntity(),
  });

  @override
  List<Object?> get props => [id, customerConfig, driverConfig, waitingConfig];
}

class CustomerCancelConfigEntity extends Equatable {
  final int freeCancelWindowMinutes;
  final double feeAfterAssigned;
  final double feeAfterArrived;
  final double outstationCancelFee;
  final double driverSharePercent;
  final double maxCancelFeeCap;

  const CustomerCancelConfigEntity({
    this.freeCancelWindowMinutes = 0,
    this.feeAfterAssigned = 0.0,
    this.feeAfterArrived = 0.0,
    this.outstationCancelFee = 0.0,
    this.driverSharePercent = 0.0,
    this.maxCancelFeeCap = 0.0,
  });

  @override
  List<Object?> get props => [
    freeCancelWindowMinutes,
    feeAfterAssigned,
    feeAfterArrived,
    outstationCancelFee,
    driverSharePercent,
    maxCancelFeeCap,
  ];
}

class DriverCancelConfigEntity extends Equatable {
  final int gracePeriodMinutes;
  final double penaltyAfterAccept;
  final double penaltyAfterArrive;
  final int weeklyFreeCancels;
  final double customerCreditAmount;

  const DriverCancelConfigEntity({
    this.gracePeriodMinutes = 0,
    this.penaltyAfterAccept = 0.0,
    this.penaltyAfterArrive = 0.0,
    this.weeklyFreeCancels = 0,
    this.customerCreditAmount = 0.0,
  });

  @override
  List<Object?> get props => [
    gracePeriodMinutes,
    penaltyAfterAccept,
    penaltyAfterArrive,
    weeklyFreeCancels,
    customerCreditAmount,
  ];
}

class WaitingConfigEntity extends Equatable {
  final int freeWaitTimeMinutes;
  final double chargePerMinute;
  final int autoCancelTimeoutMinutes;

  const WaitingConfigEntity({
    this.freeWaitTimeMinutes = 0,
    this.chargePerMinute = 0.0,
    this.autoCancelTimeoutMinutes = 0,
  });

  @override
  List<Object?> get props => [
    freeWaitTimeMinutes,
    chargePerMinute,
    autoCancelTimeoutMinutes,
  ];
}

class PaymentConfigEntity extends Equatable {
  final String id;
  final String provider;
  final String mode;
  final String keyId;
  final String currency;
  final bool isEnabled;
  final String cashfreeAppId;
  final bool cashfreeEnabled;
  final String cashfreeMode;

  const PaymentConfigEntity({
    this.id = '',
    this.provider = '',
    this.mode = '',
    this.keyId = '',
    this.currency = 'INR',
    this.isEnabled = false,
    this.cashfreeAppId = '',
    this.cashfreeEnabled = false,
    this.cashfreeMode = '',
  });

  @override
  List<Object?> get props => [
    id,
    provider,
    mode,
    keyId,
    currency,
    isEnabled,
    cashfreeAppId,
    cashfreeEnabled,
    cashfreeMode,
  ];
}
