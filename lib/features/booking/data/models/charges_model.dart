import '../../domain/entities/charges_entity.dart';

class ChargesModel extends ChargesEntity {
  const ChargesModel({
    super.id,
    super.local,
    super.outstation,
    super.permanentJobs,
    super.valetParking,
    super.chargesLimits,
    super.cancellationPolicy,
    super.paymentConfig,
    super.googleMapKey,
  });

  factory ChargesModel.fromJson(Map<String, dynamic> json) {
    final valetJson =
        json['valletparking'] ?? json['valetParking'] ?? json['valetparking'];
    final limitsJson = json['chargesLimits'];
    final policyJson = json['cancellationPolicy'];
    final paymentJson = json['paymentConfig'];

    return ChargesModel(
      id: json['_id']?.toString() ?? '',
      local: json['local'] is Map
          ? LocalChargesModel.fromJson(
              Map<String, dynamic>.from(json['local'] as Map),
            )
          : const LocalChargesEntity(),
      outstation: json['outstation'] is Map
          ? OutstationChargesModel.fromJson(
              Map<String, dynamic>.from(json['outstation'] as Map),
            )
          : const OutstationChargesEntity(),
      permanentJobs: json['permanentJobs'] is List
          ? (json['permanentJobs'] as List)
              .whereType<Map>()
              .map((e) => PermanentJobChargeModel.fromJson(
                    Map<String, dynamic>.from(e),
                  ))
              .toList()
          : const [],
      valetParking: valetJson is Map
          ? ValetParkingChargeModel.fromJson(
              Map<String, dynamic>.from(valetJson),
            )
          : const ValetParkingChargeEntity(),
      chargesLimits: limitsJson is Map
          ? ChargesLimitsModel.fromJson(
              Map<String, dynamic>.from(limitsJson),
            )
          : const ChargesLimitsEntity(),
      cancellationPolicy: policyJson is Map
          ? CancellationPolicyModel.fromJson(
              Map<String, dynamic>.from(policyJson),
            )
          : const CancellationPolicyEntity(),
      paymentConfig: paymentJson is Map
          ? PaymentConfigModel.fromJson(
              Map<String, dynamic>.from(paymentJson),
            )
          : const PaymentConfigEntity(),
      googleMapKey: json['googleMapKey']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'permanentJobs': permanentJobs
          .map((e) => e is PermanentJobChargeModel
              ? e.toJson()
              : {
                  'id': e.id,
                  'totalHours': e.totalHours,
                  'monthlySalary': e.monthlySalary,
                  'status': e.status,
                  'createdAt': e.createdAt,
                })
          .toList(),
    };
  }
}

class PermanentJobChargeModel extends PermanentJobChargeEntity {
  const PermanentJobChargeModel({
    super.id,
    super.totalHours,
    super.monthlySalary,
    super.status,
    super.createdAt,
  });

  factory PermanentJobChargeModel.fromJson(Map<String, dynamic> json) {
    return PermanentJobChargeModel(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      totalHours: json['totalHours'] is num
          ? (json['totalHours'] as num).toInt()
          : (int.tryParse(json['totalHours']?.toString() ?? '0') ?? 0),
      monthlySalary: json['monthlySalary'] is num
          ? (json['monthlySalary'] as num).toInt()
          : (int.tryParse(json['monthlySalary']?.toString() ?? '0') ?? 0),
      status: json['status']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'totalHours': totalHours,
      'monthlySalary': monthlySalary,
      'status': status,
      'createdAt': createdAt,
    };
  }
}

class LocalChargesModel extends LocalChargesEntity {
  const LocalChargesModel({super.oneWay, super.roundTrip});

  factory LocalChargesModel.fromJson(Map<String, dynamic> json) {
    final oneWayData = json['one_way'] ?? json['oneWay'];
    final roundTripData = json['round_trip'] ?? json['roundTrip'];

    return LocalChargesModel(
      oneWay: oneWayData != null && oneWayData is Map<String, dynamic>
          ? LocalTripChargesModel.fromJson(oneWayData)
          : const LocalTripChargesEntity(),
      roundTrip: roundTripData != null && roundTripData is Map<String, dynamic>
          ? LocalTripChargesModel.fromJson(roundTripData)
          : const LocalTripChargesEntity(),
    );
  }
}

class LocalTripChargesModel extends LocalTripChargesEntity {
  const LocalTripChargesModel({
    super.morningHours,
    super.nightHours,
    super.returnVehicles,
  });

  factory LocalTripChargesModel.fromJson(Map<String, dynamic> json) {
    final morningData =
        json['morningHours'] ??
        json['morning_hours'] ??
        json['dayHours'] ??
        json['day_hours'];
    final nightData = json['nightHours'] ?? json['night_hours'];
    final returnVehiclesData =
        json['returnVehicles'] ?? json['return_vehicles'];
    final List<String> parsedReturnVehicles = returnVehiclesData is List
        ? returnVehiclesData.map((e) => e.toString()).toList()
        : const [];

    return LocalTripChargesModel(
      morningHours: morningData != null && morningData is Map<String, dynamic>
          ? TimeSlotChargeModel.fromJson(morningData)
          : const TimeSlotChargeEntity(),
      nightHours: nightData != null && nightData is Map<String, dynamic>
          ? TimeSlotChargeModel.fromJson(nightData)
          : const TimeSlotChargeEntity(),
      returnVehicles: parsedReturnVehicles,
    );
  }
}

class TimeSlotChargeModel extends TimeSlotChargeEntity {
  const TimeSlotChargeModel({
    super.hours,
    super.timeRange,
    super.customerPrice,
    super.driverPrice,
    super.driverPayoutPercentage,
    super.chargeType,
    super.distanceLimit,
    super.perSecondChargeEnabled,
    super.perSecondCharge,
  });

  factory TimeSlotChargeModel.fromJson(Map<String, dynamic> json) {
    return TimeSlotChargeModel(
      hours: (json['hours'] as num?)?.toInt() ?? 0,
      timeRange: (json['timeRange'] ?? json['time_range'])?.toString() ?? '',
      customerPrice:
          ((json['customerPrice'] ?? json['customer_price'] ?? json['price'])
                  as num?)
              ?.toDouble() ??
          0.0,
      driverPrice:
          ((json['driverPrice'] ?? json['driver_price']) as num?)?.toDouble() ??
          0.0,
      driverPayoutPercentage:
          (json['driverPayoutPercentage'] as num?)?.toDouble() ?? 0.0,
      chargeType: json['chargeType']?.toString() ?? '',
      distanceLimit: (json['distanceLimit'] as num?)?.toDouble() ?? 0.0,
      perSecondChargeEnabled: json['perSecondChargeEnabled'] == true,
      perSecondCharge: (json['perSecondCharge'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class OutstationChargesModel extends OutstationChargesEntity {
  const OutstationChargesModel({super.oneWay, super.roundTrip});

  factory OutstationChargesModel.fromJson(Map<String, dynamic> json) {
    final oneWayData = json['one_way'] ?? json['oneWay'];
    final roundTripData = json['round_trip'] ?? json['roundTrip'];

    return OutstationChargesModel(
      oneWay: oneWayData != null && oneWayData is Map<String, dynamic>
          ? OutstationTripChargeModel.fromJson(oneWayData)
          : const OutstationTripChargeEntity(),
      roundTrip: roundTripData != null && roundTripData is Map<String, dynamic>
          ? OutstationTripChargeModel.fromJson(roundTripData)
          : const OutstationTripChargeEntity(),
    );
  }
}

class OutstationTripChargeModel extends OutstationTripChargeEntity {
  const OutstationTripChargeModel({
    super.day,
    super.customerPrice,
    super.driverPrice,
    super.driverPayoutPercentage,
    super.note,
    super.discountPercentage,
    super.perSecondChargeEnabled,
    super.perSecondCharge,
    super.morningHours,
    super.nightHours,
    super.returnVehicles,
  });

  factory OutstationTripChargeModel.fromJson(Map<String, dynamic> json) {
    final returnVehiclesData =
        json['returnVehicles'] ?? json['return_vehicles'];
    final List<String> parsedReturnVehicles = returnVehiclesData is List
        ? returnVehiclesData.map((e) => e.toString()).toList()
        : const [];

    final morningData = json['morningHours'] ?? json['morning_hours'];
    final nightData = json['nightHours'] ?? json['night_hours'];
    final morning = morningData is Map
        ? TimeSlotChargeModel.fromJson(Map<String, dynamic>.from(morningData))
        : const TimeSlotChargeEntity();
    final night = nightData is Map
        ? TimeSlotChargeModel.fromJson(Map<String, dynamic>.from(nightData))
        : const TimeSlotChargeEntity();

    final rawCustomerPrice =
        ((json['customerPrice'] ?? json['customer_price'] ?? json['price'])
                as num?)
            ?.toDouble() ??
        0.0;
    final rawDriverPrice =
        ((json['driverPrice'] ?? json['driver_price']) as num?)?.toDouble() ??
        0.0;

    return OutstationTripChargeModel(
      day: (json['day'] as num?)?.toInt() ?? 0,
      customerPrice:
          rawCustomerPrice > 0 ? rawCustomerPrice : morning.customerPrice,
      driverPrice: rawDriverPrice > 0 ? rawDriverPrice : morning.driverPrice,
      driverPayoutPercentage:
          (json['driverPayoutPercentage'] as num?)?.toDouble() ?? 0.0,
      note: json['note']?.toString() ?? '',
      discountPercentage:
          (json['discountPercentage'] as num?)?.toDouble() ?? 0.0,
      perSecondChargeEnabled: json['perSecondChargeEnabled'] == true,
      perSecondCharge: (json['perSecondCharge'] as num?)?.toDouble() ?? 0.0,
      morningHours: morning,
      nightHours: night,
      returnVehicles: parsedReturnVehicles,
    );
  }
}

class ValetParkingChargeModel extends ValetParkingChargeEntity {
  const ValetParkingChargeModel({
    super.person,
    super.hours,
    super.customerPrice,
    super.driverPrice,
    super.perSecondChargeEnabled,
    super.perSecondCharge,
  });

  factory ValetParkingChargeModel.fromJson(Map<String, dynamic> json) {
    return ValetParkingChargeModel(
      person: (json['person'] as num?)?.toInt() ?? 1,
      hours: (json['hours'] as num?)?.toInt() ?? 6,
      customerPrice:
          ((json['customerprice'] ?? json['customerPrice'] ?? 1200) as num)
              .toDouble(),
      driverPrice:
          ((json['driverprice'] ?? json['driverPrice'] ?? 1200) as num)
              .toDouble(),
      perSecondChargeEnabled: json['perSecondChargeEnabled'] == true,
      perSecondCharge: (json['perSecondCharge'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'person': person,
      'hours': hours,
      'customerprice': customerPrice,
      'driverprice': driverPrice,
    };
  }
}

class ChargesLimitsModel extends ChargesLimitsEntity {
  const ChargesLimitsModel({
    super.id,
    super.userReferConfig,
    super.driverReferConfig,
    super.rejectionConfig,
    super.taxConfig,
    super.jobPostingConfig,
    super.localStationRadiusKm,
  });

  factory ChargesLimitsModel.fromJson(Map<String, dynamic> json) {
    final userRefer = json['userReferConfig'];
    final driverRefer = json['driverReferConfig'];
    final rejection = json['rejectionConfig'];
    final tax = json['taxConfig'];
    final jobPosting = json['jobPostingConfig'];

    return ChargesLimitsModel(
      id: json['_id']?.toString() ?? '',
      userReferConfig: userRefer is Map
          ? UserReferConfigModel.fromJson(
              Map<String, dynamic>.from(userRefer),
            )
          : const UserReferConfigEntity(),
      driverReferConfig: driverRefer is Map
          ? DriverReferConfigModel.fromJson(
              Map<String, dynamic>.from(driverRefer),
            )
          : const DriverReferConfigEntity(),
      rejectionConfig: rejection is Map
          ? RejectionConfigModel.fromJson(
              Map<String, dynamic>.from(rejection),
            )
          : const RejectionConfigEntity(),
      taxConfig: tax is Map
          ? TaxConfigModel.fromJson(Map<String, dynamic>.from(tax))
          : const TaxConfigEntity(),
      jobPostingConfig: jobPosting is Map
          ? JobPostingConfigModel.fromJson(
              Map<String, dynamic>.from(jobPosting),
            )
          : const JobPostingConfigEntity(),
      localStationRadiusKm:
          (json['localStationRadiusKm'] as num?)?.toDouble() ?? 30.0,
    );
  }
}

class JobPostingConfigModel extends JobPostingConfigEntity {
  const JobPostingConfigModel({super.postingFee});

  factory JobPostingConfigModel.fromJson(Map<String, dynamic> json) {
    final raw = json['postingFee'];
    return JobPostingConfigModel(
      postingFee: raw is num
          ? raw.toDouble()
          : (double.tryParse(raw?.toString() ?? '') ?? 0.0),
    );
  }
}

class UserReferConfigModel extends UserReferConfigEntity {
  const UserReferConfigModel({
    super.referrerReward,
    super.refereeReward,
    super.requiredBookings,
  });

  factory UserReferConfigModel.fromJson(Map<String, dynamic> json) {
    return UserReferConfigModel(
      referrerReward: (json['referrerReward'] as num?)?.toDouble() ?? 0.0,
      refereeReward: (json['refereeReward'] as num?)?.toDouble() ?? 0.0,
      requiredBookings: (json['requiredBookings'] as num?)?.toInt() ?? 1,
    );
  }
}

class DriverReferConfigModel extends DriverReferConfigEntity {
  const DriverReferConfigModel({
    super.referrerReward,
    super.refereeReward,
    super.requiredTrips,
  });

  factory DriverReferConfigModel.fromJson(Map<String, dynamic> json) {
    return DriverReferConfigModel(
      referrerReward: (json['referrerReward'] as num?)?.toDouble() ?? 0.0,
      refereeReward: (json['refereeReward'] as num?)?.toDouble() ?? 0.0,
      requiredTrips: (json['requiredTrips'] as num?)?.toInt() ?? 1,
    );
  }
}

class RejectionConfigModel extends RejectionConfigEntity {
  const RejectionConfigModel({
    super.rejectionLimit,
    super.deductionPercentage,
  });

  factory RejectionConfigModel.fromJson(Map<String, dynamic> json) {
    return RejectionConfigModel(
      rejectionLimit: (json['rejectionLimit'] as num?)?.toInt() ?? 0,
      deductionPercentage:
          ((json['deductionAmount'] ?? json['deductionPercentage']) as num?)
              ?.toDouble() ??
          0.0,
    );
  }
}

class TaxConfigModel extends TaxConfigEntity {
  const TaxConfigModel({
    super.driverBookingGstEnabled,
    super.driverBookingGstPercentage,
    super.valetParkingGstEnabled,
    super.valetParkingGstPercentage,
  });

  factory TaxConfigModel.fromJson(Map<String, dynamic> json) {
    return TaxConfigModel(
      driverBookingGstEnabled: json['driverBookingGstEnabled'] != false,
      driverBookingGstPercentage:
          (json['driverBookingGstPercentage'] as num?)?.toDouble() ?? 5.0,
      valetParkingGstEnabled: json['valetParkingGstEnabled'] != false,
      valetParkingGstPercentage:
          (json['valetParkingGstPercentage'] as num?)?.toDouble() ?? 18.0,
    );
  }
}

class CancellationPolicyModel extends CancellationPolicyEntity {
  const CancellationPolicyModel({
    super.id,
    super.customerConfig,
    super.driverConfig,
    super.waitingConfig,
  });

  factory CancellationPolicyModel.fromJson(Map<String, dynamic> json) {
    final customer = json['customerConfig'];
    final driver = json['driverConfig'];
    final waiting = json['waitingConfig'];

    return CancellationPolicyModel(
      id: json['_id']?.toString() ?? '',
      customerConfig: customer is Map
          ? CustomerCancelConfigModel.fromJson(
              Map<String, dynamic>.from(customer),
            )
          : const CustomerCancelConfigEntity(),
      driverConfig: driver is Map
          ? DriverCancelConfigModel.fromJson(
              Map<String, dynamic>.from(driver),
            )
          : const DriverCancelConfigEntity(),
      waitingConfig: waiting is Map
          ? WaitingConfigModel.fromJson(Map<String, dynamic>.from(waiting))
          : const WaitingConfigEntity(),
    );
  }
}

class CustomerCancelConfigModel extends CustomerCancelConfigEntity {
  const CustomerCancelConfigModel({
    super.freeCancelWindowMinutes,
    super.feeAfterAssigned,
    super.feeAfterArrived,
    super.outstationCancelFee,
    super.driverSharePercent,
    super.maxCancelFeeCap,
  });

  factory CustomerCancelConfigModel.fromJson(Map<String, dynamic> json) {
    return CustomerCancelConfigModel(
      freeCancelWindowMinutes:
          (json['freeCancelWindowMinutes'] as num?)?.toInt() ?? 0,
      feeAfterAssigned: (json['feeAfterAssigned'] as num?)?.toDouble() ?? 0.0,
      feeAfterArrived: (json['feeAfterArrived'] as num?)?.toDouble() ?? 0.0,
      outstationCancelFee:
          (json['outstationCancelFee'] as num?)?.toDouble() ?? 0.0,
      driverSharePercent:
          (json['driverSharePercent'] as num?)?.toDouble() ?? 0.0,
      maxCancelFeeCap: (json['maxCancelFeeCap'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class DriverCancelConfigModel extends DriverCancelConfigEntity {
  const DriverCancelConfigModel({
    super.gracePeriodMinutes,
    super.penaltyAfterAccept,
    super.penaltyAfterArrive,
    super.weeklyFreeCancels,
    super.customerCreditAmount,
  });

  factory DriverCancelConfigModel.fromJson(Map<String, dynamic> json) {
    return DriverCancelConfigModel(
      gracePeriodMinutes: (json['gracePeriodMinutes'] as num?)?.toInt() ?? 0,
      penaltyAfterAccept:
          (json['penaltyAfterAccept'] as num?)?.toDouble() ?? 0.0,
      penaltyAfterArrive:
          (json['penaltyAfterArrive'] as num?)?.toDouble() ?? 0.0,
      weeklyFreeCancels: (json['weeklyFreeCancels'] as num?)?.toInt() ?? 0,
      customerCreditAmount:
          (json['customerCreditAmount'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class WaitingConfigModel extends WaitingConfigEntity {
  const WaitingConfigModel({
    super.freeWaitTimeMinutes,
    super.chargePerMinute,
    super.autoCancelTimeoutMinutes,
  });

  factory WaitingConfigModel.fromJson(Map<String, dynamic> json) {
    return WaitingConfigModel(
      freeWaitTimeMinutes: (json['freeWaitTimeMinutes'] as num?)?.toInt() ?? 0,
      chargePerMinute: (json['chargePerMinute'] as num?)?.toDouble() ?? 0.0,
      autoCancelTimeoutMinutes:
          (json['autoCancelTimeoutMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}

class PaymentConfigModel extends PaymentConfigEntity {
  const PaymentConfigModel({
    super.id,
    super.provider,
    super.mode,
    super.keyId,
    super.currency,
    super.isEnabled,
    super.cashfreeAppId,
    super.cashfreeEnabled,
    super.cashfreeMode,
  });

  factory PaymentConfigModel.fromJson(Map<String, dynamic> json) {
    return PaymentConfigModel(
      id: json['_id']?.toString() ?? '',
      provider: json['provider']?.toString() ?? '',
      mode: json['mode']?.toString() ?? '',
      keyId: json['keyId']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'INR',
      isEnabled: json['isEnabled'] == true,
      cashfreeAppId: json['cashfreeAppId']?.toString() ?? '',
      cashfreeEnabled: json['cashfreeEnabled'] == true,
      cashfreeMode: json['cashfreeMode']?.toString() ?? '',
    );
  }
}
