import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../../../core/cache/charges_cache.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../bloc/flow/booking_flow_bloc.dart';
import '../../bloc/flow/booking_flow_event.dart';
import '../../bloc/flow/booking_flow_state.dart';

class StepSchedule extends StatefulWidget {
  const StepSchedule({super.key});

  @override
  State<StepSchedule> createState() => _StepScheduleState();
}

class _StepScheduleState extends State<StepSchedule> {
  Future<void> _pickDateTime(
    BuildContext context,
    DateTime? currentDate,
    TimeOfDay? currentTime,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initialDate = (currentDate != null && !currentDate.isBefore(today))
        ? currentDate
        : today;

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(primary: AppColors.primary),
          ),
          child: child!,
        );
      },
    );

    if (date == null || !context.mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: currentTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(primary: AppColors.primary),
          ),
          child: child!,
        );
      },
    );

    if (time == null || !context.mounted) return;

    final selectedDateTime = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );

    if (selectedDateTime.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a future date and time'),
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    context.read<BookingFlowBloc>().add(
      UpdateScheduleEvent(
        date: date,
        hour: time.hour,
        minute: time.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BookingFlowBloc, BookingFlowState>(
      builder: (context, state) {
        final scheduleDate = state.request.scheduleDate;
        final scheduleHour = state.request.scheduleHour;
        final scheduleMinute = state.request.scheduleMinute;
        final hasSchedule =
            scheduleDate != null &&
            scheduleHour != null &&
            scheduleMinute != null;
        final TimeOfDay? scheduleTime = hasSchedule
            ? TimeOfDay(hour: scheduleHour, minute: scheduleMinute)
            : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Pickup Date & Time Header
            const Text(
              'Pickup Date & Time',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),

            // Pickup Date & Time Selector Card
            InkWell(
              onTap: () => _pickDateTime(context, scheduleDate, scheduleTime),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: hasSchedule
                        ? Colors.green.shade400
                        : Colors.grey.shade300,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_month, color: Colors.green),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${state.request.isOutstation ? 'Outstation' : 'Local'} • ${state.request.tripType}',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hasSchedule
                                ? '${DateFormat('dd MMM yyyy').format(scheduleDate)} at ${scheduleTime!.format(context)}'
                                : 'Select Pickup Date & Time',
                            style: TextStyle(
                              fontWeight: hasSchedule
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              fontSize: 14,
                              color: hasSchedule
                                  ? Colors.black87
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.edit_calendar,
                      color: Colors.black54,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
            if (hasSchedule && !state.request.isOutstation)
              _buildDistanceLimitAlert(state),
          ],
        );
      },
    );
  }

  Widget _buildDistanceLimitAlert(BookingFlowState state) {
    final charges = state.charges ?? ChargesCache.instance.charges;
    if (charges == null) return const SizedBox.shrink();

    final bool isOneWay = !state.request.tripType.toLowerCase().contains(
      'round',
    );
    final trip = isOneWay ? charges.local.oneWay : charges.local.roundTrip;
    final morning = trip.morningHours;
    final night = trip.nightHours;

    final localRadiusKm = charges.chargesLimits.localStationRadiusKm;
    final bool hasSlotLimits =
        morning.distanceLimit > 0 || night.distanceLimit > 0;

    if (!hasSlotLimits && localRadiusKm <= 0) {
      return const SizedBox.shrink();
    }

    String formatLimit(double limit) =>
        limit % 1 == 0 ? limit.toInt().toString() : limit.toStringAsFixed(1);

    final morningRange = morning.timeRange.trim();
    final nightRange = night.timeRange.trim();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.green.shade50.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.route_rounded,
                  size: 16,
                  color: Colors.green.shade800,
                ),
                const SizedBox(width: 6),
                Text(
                  'Distance Limits',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.green.shade900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (morning.distanceLimit > 0)
              _buildSlotLimitRow(
                icon: Icons.wb_sunny_rounded,
                iconColor: Colors.orange.shade600,
                label: morningRange.isNotEmpty
                    ? 'Morning ($morningRange)'
                    : 'Morning',
                limitText: 'Max ${formatLimit(morning.distanceLimit)} km',
              ),
            if (morning.distanceLimit > 0 && night.distanceLimit > 0)
              const SizedBox(height: 6),
            if (night.distanceLimit > 0)
              _buildSlotLimitRow(
                icon: Icons.nightlight_round,
                iconColor: Colors.indigo.shade500,
                label: nightRange.isNotEmpty ? 'Night ($nightRange)' : 'Night',
                limitText: 'Max ${formatLimit(night.distanceLimit)} km',
              ),
            if (!hasSlotLimits && localRadiusKm > 0)
              _buildSlotLimitRow(
                icon: Icons.sync_alt_rounded,
                iconColor: Colors.green.shade700,
                label: '${state.request.tripType} Radius',
                limitText: 'Max ${formatLimit(localRadiusKm)} km',
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlotLimitRow({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String limitText,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              limitText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.green.shade800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
