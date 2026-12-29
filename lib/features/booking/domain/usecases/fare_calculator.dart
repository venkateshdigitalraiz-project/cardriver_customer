import '../entities/booking_fare_result.dart';
import '../entities/charges_entity.dart';
import '../../../../features/drivers/domain/entities/driver_search_type.dart';

/// Pure Dart fare calculation engine for customer bookings.
/// Has zero Flutter or BLoC dependencies.
class FareCalculator {
  static ({int startMin, int endMin})? _parseTimeRange(String rawRange) {
    final trimmed = rawRange.trim();
    if (trimmed.isEmpty) return null;

    final List<String> parts;
    if (trimmed.contains('-')) {
      parts = trimmed.split('-');
    } else if (RegExp(r'\bto\b', caseSensitive: false).hasMatch(trimmed)) {
      parts = trimmed.split(RegExp(r'\bto\b', caseSensitive: false));
    } else {
      return null;
    }
    if (parts.length != 2) return null;

    int? parsePart(String part) {
      var cleaned = part.trim().toUpperCase();
      if (cleaned.isEmpty) return null;

      bool isAm = false;
      bool isPm = false;
      if (cleaned.endsWith('AM')) {
        isAm = true;
        cleaned = cleaned.substring(0, cleaned.length - 2).trim();
      } else if (cleaned.endsWith('PM')) {
        isPm = true;
        cleaned = cleaned.substring(0, cleaned.length - 2).trim();
      }

      final segments = cleaned.split(':');
      var hour = int.tryParse(segments[0].trim());
      final minute = segments.length > 1
          ? (int.tryParse(segments[1].trim()) ?? 0)
          : 0;
      if (hour == null || hour < 0 || hour > 24 || minute < 0 || minute >= 60) {
        return null;
      }

      if (isAm) {
        if (hour == 12) hour = 0;
      } else if (isPm) {
        if (hour < 12) hour += 12;
      }

      if (hour == 24) return 24 * 60;
      return hour * 60 + minute;
    }

    final startMin = parsePart(parts[0]);
    final endMin = parsePart(parts[1]);
    if (startMin == null || endMin == null) return null;
    return (startMin: startMin, endMin: endMin);
  }

  static bool _isMinuteInRange(int minuteOfDay, ({int startMin, int endMin}) range) {
    if (range.startMin == range.endMin) return false;
    if (range.startMin < range.endMin) {
      return minuteOfDay >= range.startMin && minuteOfDay < range.endMin;
    }
    return minuteOfDay >= range.startMin || minuteOfDay < range.endMin;
  }

  static bool? _isMorningMinute({
    required int minuteOfDay,
    required String morningTimeRange,
    required String nightTimeRange,
  }) {
    final parsedMorning = _parseTimeRange(morningTimeRange);
    if (parsedMorning != null) {
      return _isMinuteInRange(minuteOfDay, parsedMorning);
    }
    final parsedNight = _parseTimeRange(nightTimeRange);
    if (parsedNight != null) {
      return !_isMinuteInRange(minuteOfDay, parsedNight);
    }
    return null;
  }

  /// Calculates the customer fare based on trip type, slots, and API charges.
  static double calculateFare({
    required ChargesEntity? charges,
    required bool isOutstation,
    required String tripType,
    DateTime? pickupDate,
    int? pickupHour,
    int? pickupMinute,
    DateTime? pickupDateTime,
    int? usageHours,
    int? days,
  }) {
    return calculateBookingFareResult(
      charges: charges,
      isOutstation: isOutstation,
      tripType: tripType,
      pickupDate: pickupDate,
      pickupHour: pickupHour,
      pickupMinute: pickupMinute,
      pickupDateTime: pickupDateTime,
      usageHours: usageHours,
      days: days,
    ).customerFare;
  }

  /// Calculates full booking fare details including customer fare and driver earnings.
  static BookingFareResult calculateBookingFareResult({
    required ChargesEntity? charges,
    required bool isOutstation,
    required String tripType,
    DateTime? pickupDate,
    int? pickupHour,
    int? pickupMinute,
    DateTime? pickupDateTime,
    int? usageHours,
    int? days,
    int extraSeconds = 0,
  }) {
    if (charges == null) {
      return const BookingFareResult(
        customerFare: 0.0,
        driverEarnings: 0.0,
        dayHours: 0,
        nightHours: 0,
        totalDays: 0,
        searchType: DriverSearchType.local,
      );
    }

    final isRound = tripType.toLowerCase().contains('round');

    if (isOutstation) {
      final tripCharge = isRound
          ? charges.outstation.roundTrip
          : charges.outstation.oneWay;
      final int? rawDays = days ??
          (usageHours != null && usageHours > 0
              ? (usageHours >= 24 && usageHours % 24 == 0
                    ? usageHours ~/ 24
                    : usageHours)
              : null);
      if (rawDays == null || rawDays <= 0 || tripCharge.day <= 0) {
        return const BookingFareResult(
          customerFare: 0.0,
          driverEarnings: 0.0,
          totalDays: 0,
          searchType: DriverSearchType.outstation,
          isCrossedDayNight: false,
          isLocalRadius: false,
        );
      }

      final int numDays = rawDays;
      final int baseDays = tripCharge.day;
      final int effectiveHour =
          pickupHour ?? pickupDateTime?.hour ?? DateTime.now().hour;
      final int effectiveMinute =
          pickupMinute ?? pickupDateTime?.minute ?? DateTime.now().minute;
      final bool? isMorning = _isMorningMinute(
        minuteOfDay: effectiveHour * 60 + effectiveMinute,
        morningTimeRange: tripCharge.morningHours.timeRange,
        nightTimeRange: tripCharge.nightHours.timeRange,
      );

      final TimeSlotChargeEntity? activeSlot = isMorning == null
          ? null
          : (isMorning ? tripCharge.morningHours : tripCharge.nightHours);

      final double slotCustomerPrice = (activeSlot != null &&
              activeSlot.customerPrice > 0)
          ? activeSlot.customerPrice
          : tripCharge.customerPrice;
      final double slotDriverPrice = (activeSlot != null &&
              activeSlot.driverPrice > 0)
          ? activeSlot.driverPrice
          : tripCharge.driverPrice;

      final bool usePerSecond =
          (activeSlot?.perSecondChargeEnabled ?? false) &&
                  (activeSlot?.perSecondCharge ?? 0.0) > 0 ||
              (tripCharge.perSecondChargeEnabled &&
                  tripCharge.perSecondCharge > 0);
      final double perSecondRate =
          (activeSlot?.perSecondChargeEnabled ?? false) &&
                  (activeSlot?.perSecondCharge ?? 0.0) > 0
              ? activeSlot!.perSecondCharge
              : tripCharge.perSecondCharge;

      final double customerFare;
      if (slotCustomerPrice > 0) {
        customerFare = (slotCustomerPrice / baseDays) * numDays;
      } else if (usePerSecond && perSecondRate > 0) {
        customerFare = (numDays * 24 * 3600) * perSecondRate;
      } else {
        customerFare = 0.0;
      }

      final double driverEarnings = slotDriverPrice > 0
          ? (slotDriverPrice / baseDays) * numDays
          : 0.0;

      return BookingFareResult(
        customerFare: customerFare.roundToDouble(),
        driverEarnings: driverEarnings.roundToDouble(),
        totalDays: numDays,
        searchType: DriverSearchType.outstation,
        isCrossedDayNight: false,
        isLocalRadius: false,
      );
    } else {
      final tripCharge = isRound
          ? charges.local.roundTrip
          : charges.local.oneWay;
      final morning = tripCharge.morningHours;
      final night = tripCharge.nightHours;

      if (usageHours == null || usageHours <= 0) {
        return const BookingFareResult(
          customerFare: 0.0,
          driverEarnings: 0.0,
          dayHours: 0,
          nightHours: 0,
          totalDays: 0,
          searchType: DriverSearchType.local,
        );
      }

      final int effectiveHour =
          pickupHour ?? pickupDateTime?.hour ?? DateTime.now().hour;
      final int effectiveMinute =
          pickupMinute ?? pickupDateTime?.minute ?? DateTime.now().minute;
      final int startMinuteOfDay = effectiveHour * 60 + effectiveMinute;

      final bool? isMorning = _isMorningMinute(
        minuteOfDay: startMinuteOfDay,
        morningTimeRange: morning.timeRange,
        nightTimeRange: night.timeRange,
      );
      if (isMorning == null) {
        return const BookingFareResult(
          customerFare: 0.0,
          driverEarnings: 0.0,
          dayHours: 0,
          nightHours: 0,
          totalDays: 0,
          searchType: DriverSearchType.local,
        );
      }

      final activeSlot = isMorning ? morning : night;
      final double customerHourlyRate =
          (activeSlot.hours > 0 && activeSlot.customerPrice > 0)
          ? (activeSlot.customerPrice / activeSlot.hours)
          : 0.0;
      final double driverHourlyRate =
          (activeSlot.hours > 0 && activeSlot.driverPrice > 0)
          ? (activeSlot.driverPrice / activeSlot.hours)
          : 0.0;

      final double additionalCustomerCharge =
          (extraSeconds > 0 &&
              activeSlot.perSecondChargeEnabled &&
              activeSlot.perSecondCharge > 0)
          ? (extraSeconds * activeSlot.perSecondCharge)
          : 0.0;

      final double customerFare =
          (customerHourlyRate * usageHours) + additionalCustomerCharge;
      final double driverEarnings = driverHourlyRate * usageHours;

      return BookingFareResult(
        customerFare: customerFare.roundToDouble(),
        driverEarnings: driverEarnings.roundToDouble(),
        dayHours: isMorning ? usageHours : 0,
        nightHours: isMorning ? 0 : usageHours,
        dayMinutes: isMorning ? usageHours * 60 : 0,
        nightMinutes: isMorning ? 0 : usageHours * 60,
        totalDays: 0,
        searchType: DriverSearchType.local,
        isCrossedDayNight: false,
        isLocalRadius: true,
      );
    }
  }
}
