import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/usecases/submit_rating_usecase.dart';
import '../bloc/rating_bloc.dart';
import '../bloc/rating_event.dart';
import '../bloc/rating_state.dart';

void showTripCompletedReviewSheet(
  BuildContext context,
  TripCompletedSocketData data,
) {
  final submitRatingUseCase = context.read<SubmitRatingUseCase>();

  final amountStr = data.totalAmount != null
      ? (data.totalAmount! % 1 == 0
            ? '₹${data.totalAmount!.toInt()}'
            : '₹${data.totalAmount!.toStringAsFixed(1)}')
      : '';
  final distStr = data.actualDistance != null
      ? '${data.actualDistance!.toStringAsFixed(1)} km'
      : '';

  String formatTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    try {
      final dt = DateTime.parse(raw).toLocal();
      final hour = dt.hour == 0
          ? 12
          : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
      final period = dt.hour >= 12 ? 'PM' : 'AM';
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$hour:$minute $period';
    } catch (_) {
      return raw;
    }
  }

  final startedStr = formatTime(data.tripStartedAt);
  final completedStr = formatTime(data.tripCompletedAt);

  String durationStr = '';
  if (data.tripStartedAt != null && data.tripCompletedAt != null) {
    try {
      final start = DateTime.parse(data.tripStartedAt!);
      final end = DateTime.parse(data.tripCompletedAt!);
      final mins = end.difference(start).inMinutes;
      if (mins < 60) {
        durationStr = '$mins min${mins == 1 ? '' : 's'}';
      } else {
        durationStr = '${mins ~/ 60}h ${mins % 60}m';
      }
    } catch (_) {}
  }

  const List<String> quickTags = [
    'Polite Driver',
    'On Time',
    'Safe Driving',
    'Smooth Ride',
    'Clean Car',
  ];

  String ratingLabel(double score) {
    if (score >= 5) return '5.0 • Excellent!';
    if (score >= 4) return '4.0 • Great Ride!';
    if (score >= 3) return '3.0 • Good';
    if (score >= 2) return '2.0 • Fair';
    return '1.0 • Needs Improvement';
  }

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) {
      return BlocProvider<RatingBloc>(
        create: (_) => RatingBloc(submitRatingUseCase: submitRatingUseCase),
        child: BlocConsumer<RatingBloc, RatingState>(
          listenWhen: (prev, curr) => prev.status != curr.status,
          listener: (ratingCtx, ratingState) {
            if (ratingState.status == RatingSubmissionStatus.success) {
              Navigator.of(sheetCtx).pop();
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('Thank you! Your review has been submitted.'),
                      ),
                    ],
                  ),
                  backgroundColor: const Color(0xFF10B981),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            } else if (ratingState.status == RatingSubmissionStatus.failure &&
                ratingState.errorMessage != null) {
              ScaffoldMessenger.of(ratingCtx).showSnackBar(
                SnackBar(
                  content: Text(ratingState.errorMessage!),
                  backgroundColor: AppColors.error,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          builder: (ratingCtx, ratingState) {
            final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
            return PopScope(
              canPop: false,
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottomInset),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 42,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Success Gradient Banner
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF059669), Color(0xFF10B981)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF10B981,
                                  ).withValues(alpha: 0.28),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.verified_rounded,
                                            color: Colors.white,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            data.bookingId.isNotEmpty
                                                ? '#${data.bookingId}'
                                                : 'TRIP COMPLETED',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () {
                                        Navigator.of(sheetCtx).pop();
                                      },
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.18,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.1,
                                        ),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    color: Color(0xFF059669),
                                    size: 32,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  data.message.isNotEmpty
                                      ? data.message
                                      : 'Trip Completed Successfully!',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                if (amountStr.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    amountStr,
                                    style: const TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                  Text(
                                    'Total Fare',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          if (distStr.isNotEmpty ||
                              durationStr.isNotEmpty ||
                              startedStr.isNotEmpty ||
                              completedStr.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Column(
                                children: [
                                  if (distStr.isNotEmpty) ...[
                                    _buildMetricRow(
                                      icon: Icons.straighten_rounded,
                                      label: 'Distance',
                                      value: distStr,
                                    ),
                                    if (durationStr.isNotEmpty ||
                                        startedStr.isNotEmpty ||
                                        completedStr.isNotEmpty)
                                      const Divider(height: 14, thickness: 0.5),
                                  ],
                                  if (durationStr.isNotEmpty) ...[
                                    _buildMetricRow(
                                      icon: Icons.timer_outlined,
                                      label: 'Duration',
                                      value: durationStr,
                                    ),
                                    if (startedStr.isNotEmpty ||
                                        completedStr.isNotEmpty)
                                      const Divider(height: 14, thickness: 0.5),
                                  ],
                                  if (startedStr.isNotEmpty) ...[
                                    _buildMetricRow(
                                      icon: Icons.play_arrow_outlined,
                                      label: 'Started At',
                                      value: startedStr,
                                    ),
                                    if (completedStr.isNotEmpty)
                                      const Divider(height: 14, thickness: 0.5),
                                  ],
                                  if (completedStr.isNotEmpty)
                                    _buildMetricRow(
                                      icon: Icons.flag_outlined,
                                      label: 'Completed At',
                                      value: completedStr,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Driver Review & Rating Card
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      (data.driverName ?? '').isNotEmpty
                                          ? 'Rate ${data.driverName}'
                                          : 'Rate Your Driver',
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        ratingLabel(ratingState.rating),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFB45309),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: List.generate(5, (index) {
                                    final starValue = index + 1.0;
                                    final isSelected =
                                        starValue <= ratingState.rating;
                                    return GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        ratingCtx.read<RatingBloc>().add(
                                          ChangeRatingScoreEvent(starValue),
                                        );
                                      },
                                      child: AnimatedScale(
                                        scale: isSelected ? 1.12 : 1.0,
                                        duration: const Duration(
                                          milliseconds: 150,
                                        ),
                                        child: Icon(
                                          isSelected
                                              ? Icons.star_rounded
                                              : Icons.star_border_rounded,
                                          size: 38,
                                          color: isSelected
                                              ? const Color(0xFFF59E0B)
                                              : Colors.grey.shade300,
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                                const SizedBox(height: 14),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: quickTags.map((tag) {
                                    final selected = ratingState.selectedTags
                                        .contains(tag);
                                    return InkWell(
                                      onTap: () {
                                        ratingCtx.read<RatingBloc>().add(
                                          ToggleRatingTagEvent(tag),
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(20),
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 160,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? const Color(0xFFECFDF5)
                                              : const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          border: Border.all(
                                            color: selected
                                                ? const Color(0xFF10B981)
                                                : const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: Text(
                                          tag,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: selected
                                                ? const Color(0xFF047857)
                                                : const Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 14),
                                TextField(
                                  maxLines: 2,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF0F172A),
                                  ),
                                  onChanged: (value) {
                                    ratingCtx.read<RatingBloc>().add(
                                      ChangeCommentEvent(value),
                                    );
                                  },
                                  decoration: InputDecoration(
                                    hintText:
                                        'Share your ride experience (optional)...',
                                    hintStyle: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.grey.shade400,
                                    ),
                                    filled: true,
                                    fillColor: const Color(0xFFF8FAFC),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(
                                        color: Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(
                                        color: Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(
                                        color: Color(0xFF10B981),
                                        width: 1.4,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed:
                                  ratingState.status ==
                                      RatingSubmissionStatus.loading
                                  ? null
                                  : () {
                                      ratingCtx.read<RatingBloc>().add(
                                        SubmitRatingEvent(
                                          bookingId: data.bookingId,
                                          driverId: data.driverId,
                                          driverName: data.driverName,
                                        ),
                                      );
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                              child:
                                  ratingState.status ==
                                      RatingSubmissionStatus.loading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Submit Review & Done',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.grey.shade600,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            child: const Text(
                              'Skip',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

Widget _buildMetricRow({
  required IconData icon,
  required String label,
  required String value,
}) {
  return Row(
    children: [
      Icon(icon, size: 16, color: Colors.grey.shade600),
      const SizedBox(width: 8),
      Text(
        label,
        style: TextStyle(
          fontSize: 13,
          color: Colors.grey.shade600,
          fontWeight: FontWeight.w500,
        ),
      ),
      const Spacer(),
      Text(
        value,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF0F172A),
        ),
      ),
    ],
  );
}
