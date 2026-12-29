// import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
// import 'package:google_places_flutter/model/prediction.dart';
// import 'package:http/http.dart' as http;
import '../../../../core/cache/charges_cache.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/place_address_utils.dart';
import '../../data/datasources/jobs_remote_datasource.dart';
import '../../data/repositories/jobs_repository_impl.dart';
import '../../domain/entities/create_job_request_entity.dart';
import '../../domain/usecases/post_user_job_usecase.dart';
import '../../../booking/domain/usecases/get_charges_usecase.dart';
import '../../../booking/presentation/bloc/payment/booking_payment_bloc.dart';
import '../../../booking/presentation/bloc/payment/booking_payment_event.dart';
import '../../../booking/presentation/bloc/payment/booking_payment_state.dart';
import '../bloc/post_job_bloc.dart';
import '../bloc/post_job_event.dart';
import '../bloc/post_job_state.dart';

class PostDriverJobScreen extends StatelessWidget {
  const PostDriverJobScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => PostJobBloc(
            postUserJobUseCase: PostUserJobUseCase(
              JobsRepositoryImpl(remoteDataSource: JobsRemoteDataSourceImpl()),
            ),
            getChargesUseCase: context.read<GetChargesUseCase>(),
          )..add(const LoadJobChargesEvent()),
        ),
        BlocProvider(create: (_) => BookingPaymentBloc()),
      ],
      child: const _PostDriverJobView(),
    );
  }
}

class _PostDriverJobView extends StatefulWidget {
  const _PostDriverJobView();

  @override
  State<_PostDriverJobView> createState() => _PostDriverJobViewState();
}

class _PostDriverJobViewState extends State<_PostDriverJobView> {
  // static const String _apiKey = ApiEndpoints.googleApiKey;
  final _formKey = GlobalKey<FormState>();
  final FocusNode _locationFocus = FocusNode();

  late final TextEditingController _titleController;
  late final TextEditingController _salaryController;
  late final TextEditingController _locationController;
  late final TextEditingController _joiningDateDisplayController;
  late final TextEditingController _descriptionController;

  DateTime _selectedDate = DateTime.now().add(const Duration(days: 7));
  String _selectedJobType = 'full_time';
  int? _selectedTotalHours;
  int? _minMonthlySalary;
  String _selectedPaymentMethod = 'razorpay';
  bool _isAwaitingRazorpay = false;
  bool _razorpayCompleted = false;
  CreateJobRequestEntity? _pendingJobRequest;
  String? _pendingJobId;
  String? _pendingOrderId;
  String? _lastRazorpayPaymentId;
  String? _lastRazorpayOrderId;
  String? _lastRazorpaySignature;

  void _showJobVerifyPaymentRetryDialog(
    BuildContext context, {
    required String errorMessage,
    required String jobId,
    required String orderId,
    required String paymentId,
    required String signature,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red.shade700),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Payment Verification Failed',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Razorpay payment succeeded, but verifying it with the server failed:\n\n$errorMessage',
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            if (paymentId.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Payment ID: $paymentId',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _pendingJobRequest = null;
                _pendingJobId = null;
                _pendingOrderId = null;
                _lastRazorpayPaymentId = null;
                _lastRazorpayOrderId = null;
                _lastRazorpaySignature = null;
                _isAwaitingRazorpay = false;
                _razorpayCompleted = false;
              });
              context.read<PostJobBloc>().add(const ResetJobPostEvent());
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Close'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              context.read<PostJobBloc>().add(
                VerifyJobPaymentEvent(
                  jobId: jobId,
                  razorpayOrderId: orderId,
                  razorpayPaymentId: paymentId,
                  razorpaySignature: signature,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.info,
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry Verification'),
          ),
        ],
      ),
    );
  }

  double get _paymentFee {
    final blocFee = context.read<PostJobBloc>().state.jobPostingFee;
    if (blocFee > 0) return blocFee;
    return ChargesCache
            .instance
            .charges
            ?.chargesLimits
            .jobPostingConfig
            .postingFee ??
        0.0;
  }

  final Map<String, String> _jobTypeLabels = {
    'full_time': 'Full Time',
    'part_time': 'Part Time',
    'contract': 'Contractual',
    'temporary': 'Temporary / On-Demand',
  };

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: 'Private Chauffeur for Luxury Sedan',
    );
    _salaryController = TextEditingController();
    _locationController = TextEditingController(
      text: 'Jubilee Hills, Hyderabad',
    );
    _descriptionController = TextEditingController(
      text:
          'Looking for a punctual, well-mannered private driver for daily office commute and occasional weekend family trips. Minimum 3 years experience with luxury sedans.',
    );
    _joiningDateDisplayController = TextEditingController();
    _updateDateDisplay();
  }

  void _updateDateDisplay() {
    final d = _selectedDate.day.toString().padLeft(2, '0');
    final m = _monthName(_selectedDate.month);
    final y = _selectedDate.year.toString();
    _joiningDateDisplayController.text = '$d $m $y';
  }

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return (month >= 1 && month <= 12) ? months[month - 1] : '';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _salaryController.dispose();
    _locationController.dispose();
    _locationFocus.dispose();
    _joiningDateDisplayController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  double? _selectedLat;
  double? _selectedLng;

  Future<void> _openMapPicker() async {
    _locationFocus.unfocus();
    final result = await context.push<PlaceAddressDetails>(
      AppRoutes.locationPickerMap,
      extra: {'initialLat': _selectedLat, 'initialLng': _selectedLng},
    );

    if (result != null) {
      _selectedLat = result.lat;
      _selectedLng = result.lng;
      final display = result.formattedAddress.isNotEmpty
          ? result.formattedAddress
          : result.shortAddress;
      _locationController.text = display;
      setState(() {});
      _formKey.currentState?.validate();
    }
  }

  Future<void> _pickJoiningDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(now) ? now : _selectedDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.info,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _updateDateDisplay();
      });
      _formKey.currentState?.validate();
    }
  }

  bool _isRazorpayEnabled() {
    final paymentConfig = ChargesCache.instance.charges?.paymentConfig;
    return paymentConfig != null &&
        paymentConfig.isEnabled &&
        paymentConfig.provider.toLowerCase() == 'razorpay' &&
        paymentConfig.keyId.trim().isNotEmpty;
  }

  CreateJobRequestEntity? _validateAndBuildJobRequest({
    required String paymentMethod,
  }) {
    if (!_formKey.currentState!.validate()) {
      return null;
    }

    if (_locationController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please search and select a work location'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return null;
    }

    if (_selectedTotalHours == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select working hours from the dropdown'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return null;
    }

    final salary = int.tryParse(
      _salaryController.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );

    if (salary == null || salary <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter a valid monthly salary'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return null;
    }

    if (_minMonthlySalary != null && salary < _minMonthlySalary!) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Monthly salary cannot be less than ₹$_minMonthlySalary for $_selectedTotalHours hours/day',
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return null;
    }

    // Format ISO 8601 UTC timestamp: e.g. 2026-12-01T00:00:00.000Z
    final isoDate = DateTime.utc(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    ).toIso8601String();

    return CreateJobRequestEntity(
      title: _titleController.text.trim(),
      monthlySalary: salary,
      totalHours: _selectedTotalHours!,
      joiningDate: isoDate,
      description: _descriptionController.text.trim(),
      paymentAmount: _paymentFee,
      paymentMethod: paymentMethod,
      location: _locationController.text.trim(),
      jobType: _selectedJobType,
    );
  }

  void _onPostJobPressed() {
    final request = _validateAndBuildJobRequest(
      paymentMethod: 'razorpay',
    );
    if (request == null) return;

    final paymentConfig = ChargesCache.instance.charges?.paymentConfig;
    if (_paymentFee > 0) {
      if (paymentConfig == null ||
          !paymentConfig.isEnabled ||
          paymentConfig.provider.toLowerCase() != 'razorpay' ||
          paymentConfig.keyId.trim().isEmpty) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Razorpay is not configured on this server (/api/common/charges).',
            ),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      setState(() {
        _selectedPaymentMethod = 'razorpay';
        _isAwaitingRazorpay = true;
        _razorpayCompleted = false;
        _pendingJobRequest = request;
        _pendingJobId = null;
        _pendingOrderId = null;
        _lastRazorpayPaymentId = null;
        _lastRazorpayOrderId = null;
        _lastRazorpaySignature = null;
      });
      context.read<PostJobBloc>().add(SubmitJobPostEvent(request));
      return;
    }

    setState(() {
      _selectedPaymentMethod = 'razorpay';
      _isAwaitingRazorpay = false;
      _razorpayCompleted = true;
      _pendingJobRequest = null;
    });
    context.read<PostJobBloc>().add(
      SubmitJobPostEvent(request),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.textPrimary,
            size: 20,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Post a Driver Job',
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: BlocListener<BookingPaymentBloc, BookingPaymentState>(
        listener: (context, paymentState) {
          if (paymentState.status == BookingPaymentStatus.success) {
            final paymentId = paymentState.paymentId ?? '';
            final orderId = (paymentState.orderId?.trim().isNotEmpty ?? false)
                ? paymentState.orderId!.trim()
                : (_pendingOrderId ?? '');
            final signature = paymentState.signature ?? '';
            final jobId = _pendingJobId ?? paymentState.bookingId ?? '';

            _lastRazorpayPaymentId = paymentId;
            _lastRazorpayOrderId = orderId;
            _lastRazorpaySignature = signature;

            context.read<BookingPaymentBloc>().add(
              const ResetBookingPaymentEvent(),
            );

            debugPrint(
              '🔐 [PostDriverJob] Dispatching VerifyJobPaymentEvent -> '
              'jobId=$jobId, razorpayOrderId=$orderId, '
              'razorpayPaymentId=$paymentId, razorpaySignature=$signature',
            );

            context.read<PostJobBloc>().add(
              VerifyJobPaymentEvent(
                jobId: jobId,
                razorpayOrderId: orderId,
                razorpayPaymentId: paymentId,
                razorpaySignature: signature,
              ),
            );
          } else if (paymentState.status == BookingPaymentStatus.failure) {
            _pendingJobRequest = null;
            _pendingJobId = null;
            _pendingOrderId = null;
            _lastRazorpayPaymentId = null;
            _lastRazorpayOrderId = null;
            _lastRazorpaySignature = null;
            setState(() {
              _isAwaitingRazorpay = false;
              _razorpayCompleted = false;
            });
            context.read<PostJobBloc>().add(const ResetJobPostEvent());
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  paymentState.errorMessage ??
                      'Payment failed or was cancelled. Please try again.',
                ),
                backgroundColor: Colors.red.shade700,
                behavior: SnackBarBehavior.floating,
              ),
            );
            context.read<BookingPaymentBloc>().add(
              const ResetBookingPaymentEvent(),
            );
          }
        },
        child: BlocConsumer<PostJobBloc, PostJobState>(
          listenWhen: (previous, current) =>
              previous.isSuccess != current.isSuccess ||
              previous.isFailure != current.isFailure ||
              previous.paymentVerified != current.paymentVerified ||
              (current.errorMessage != null &&
                  previous.errorMessage != current.errorMessage) ||
              (current.paymentVerifyError != null &&
                  previous.paymentVerifyError != current.paymentVerifyError) ||
              (previous.permanentJobs != current.permanentJobs &&
                  current.permanentJobs.isNotEmpty),
          listener: (context, state) {
            if (state.permanentJobs.isNotEmpty && _selectedTotalHours == null) {
              final defaultJob = state.permanentJobs.first;
              setState(() {
                _selectedTotalHours = defaultJob.totalHours;
                _minMonthlySalary = defaultJob.monthlySalary;
                if (_salaryController.text.trim().isEmpty) {
                  _salaryController.text = defaultJob.monthlySalary.toString();
                }
              });
            }

            if (state.paymentVerified) {
              final verifyResp = state.paymentVerifyResponse;
              final bool alreadyPaid = verifyResp?['alreadyPaid'] == true;
              final String? serverMsg = verifyResp?['message']?.toString();

              setState(() {
                _isAwaitingRazorpay = false;
                _razorpayCompleted = true;
                _pendingJobRequest = null;
                _pendingJobId = null;
                _pendingOrderId = null;
                _lastRazorpayPaymentId = null;
                _lastRazorpayOrderId = null;
                _lastRazorpaySignature = null;
              });

              if (alreadyPaid) {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      (serverMsg != null && serverMsg.trim().isNotEmpty)
                          ? serverMsg
                          : 'Payment is already verified',
                    ),
                    backgroundColor: AppColors.secondary,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
              return;
            }

            if (state.paymentVerifyError != null &&
                state.paymentVerifyError!.isNotEmpty) {
              _showJobVerifyPaymentRetryDialog(
                context,
                errorMessage: state.paymentVerifyError!,
                jobId: _pendingJobId ?? '',
                orderId: _lastRazorpayOrderId ?? _pendingOrderId ?? '',
                paymentId: _lastRazorpayPaymentId ?? '',
                signature: _lastRazorpaySignature ?? '',
              );
              return;
            }

            if (state.isSuccess) {
              if (_isAwaitingRazorpay && !_razorpayCompleted && _paymentFee > 0) {
                final jobId = state.response?.data?.jobId ?? '';
                final orderId = state.response?.data?.razorpayOrderId;
                _pendingJobId = jobId;
                _pendingOrderId = orderId;

                final paymentConfig =
                    ChargesCache.instance.charges?.paymentConfig;
                if (paymentConfig != null &&
                    paymentConfig.isEnabled &&
                    paymentConfig.provider.toLowerCase() == 'razorpay' &&
                    paymentConfig.keyId.trim().isNotEmpty) {
                  context.read<BookingPaymentBloc>().add(
                    StartRazorpayPaymentEvent(
                      keyId: paymentConfig.keyId,
                      amountInInr: _paymentFee,
                      currency: paymentConfig.currency,
                      bookingId: jobId,
                      orderId: orderId,
                      description: jobId.isNotEmpty
                          ? 'Job Post #$jobId'
                          : 'Job Posting Fee',
                    ),
                  );
                  return;
                }
              }
              _pendingJobRequest = null;
            }

            if (state.isFailure && state.errorMessage != null) {
              setState(() {
                _isAwaitingRazorpay = false;
                _razorpayCompleted = false;
                _pendingJobRequest = null;
              });
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(state.errorMessage!)),
                    ],
                  ),
                  backgroundColor: Colors.red.shade700,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );
            }
          },
          builder: (context, state) {
            final bool showSuccess =
                state.isSuccess &&
                (!_isAwaitingRazorpay &&
                    (_selectedPaymentMethod != 'razorpay' ||
                        !_isRazorpayEnabled() ||
                        _paymentFee <= 0 ||
                        (_razorpayCompleted && state.paymentVerified)));
            if (showSuccess) {
              return _buildSuccessView(context, state);
            }

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Banner Card
                  _buildHeaderBanner(),
                  const SizedBox(height: 20),

                  // Job Title
                  _buildSectionHeader('Job Title *'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _titleController,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    decoration: _inputDecoration(
                      hint: 'e.g. Private Chauffeur for Luxury Sedan',
                      prefixIcon: Icons.badge_outlined,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Enter job title'
                        : null,
                  ),
                  const SizedBox(height: 18),

                  // Job Type Selection
                  _buildSectionHeader('Job Type *'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _jobTypeLabels.entries.map((entry) {
                      final isSelected = _selectedJobType == entry.key;
                      return ChoiceChip(
                        label: Text(entry.value),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() => _selectedJobType = entry.key);
                          }
                        },
                        selectedColor: AppColors.info,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.textSecondary,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.w500,
                          fontSize: 12.5,
                        ),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.info
                                : AppColors.border,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // Working Hours Dropdown
                  _buildSectionHeader('Working Hours (Per Day) *'),
                  const SizedBox(height: 6),
                  _buildHoursDropdown(state),
                  const SizedBox(height: 18),

                  // Monthly Salary & Joining Date Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Monthly Salary
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionHeader('Monthly Salary (₹) *'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _salaryController,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                              decoration: _inputDecoration(
                                hint: _minMonthlySalary != null
                                    ? 'Min ₹$_minMonthlySalary'
                                    : 'Select hours first',
                                prefixText: '₹ ',
                                errorMaxLines: 3,
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Enter salary';
                                }
                                final salary = int.tryParse(
                                  v.trim().replaceAll(RegExp(r'[^0-9]'), ''),
                                );
                                if (salary == null) {
                                  return 'Numbers only';
                                }
                                if (_minMonthlySalary != null &&
                                    salary < _minMonthlySalary!) {
                                  return 'Minimum ₹$_minMonthlySalary required';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      // Joining Date
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionHeader('Joining Date *'),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: _pickJoiningDate,
                              borderRadius: BorderRadius.circular(12),
                              child: IgnorePointer(
                                child: TextFormField(
                                  controller: _joiningDateDisplayController,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                  decoration: _inputDecoration(
                                    hint: 'DD MMM YYYY',
                                    prefixIcon: Icons.calendar_month_rounded,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Location
                  _buildSectionHeader('Work Location / Area *'),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: _openMapPicker,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: AppColors.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _locationController.text.isNotEmpty
                                  ? _locationController.text
                                  : 'Search for a location on map…',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: _locationController.text.isNotEmpty
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                                fontWeight: _locationController.text.isNotEmpty
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_locationController.text.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _locationController.clear();
                                setState(() {});
                              },
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  Icons.close,
                                  color: AppColors.textSecondary,
                                  size: 18,
                                ),
                              ),
                            )
                          else
                            const Icon(
                              Icons.map_rounded,
                              color: AppColors.info,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Description
                  _buildSectionHeader('Job Description & Requirements *'),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _descriptionController,
                    maxLines: 4,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.textPrimary,
                    ),
                    decoration: _inputDecoration(
                      hint:
                          'Describe daily duties, preferred working hours, vehicle type, and experience requirements...',
                      prefixIcon: null,
                    ),
                    validator: (v) => (v == null || v.trim().length < 10)
                        ? 'Please write at least 10 characters'
                        : null,
                  ),
                  const SizedBox(height: 22),

                  // Payment & Verification Fee Card
                  // _buildPaymentSummaryCard(),
                  // const SizedBox(height: 24),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed:
                          (state.isLoading ||
                              state.isVerifyingPayment ||
                              _isAwaitingRazorpay)
                          ? null
                          : _onPostJobPressed,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.info,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: (state.isLoading || state.isVerifyingPayment)
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text(
                                  'Posting Job...',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.flash_on_rounded, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Post Job Requirement',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _buildHeaderBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.info, AppColors.info],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.info.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reach Verified Drivers Instantly',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Your requirement is broadcasted to verified, licensed drivers matching your location & vehicle.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHoursDropdown(PostJobState state) {
    if (state.isLoadingCharges) {
      return Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.info,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Loading hours...',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    final options = state.permanentJobs;

    if (_selectedTotalHours == null && options.isNotEmpty) {
      final defaultJob = options.first;
      _selectedTotalHours = defaultJob.totalHours;
      _minMonthlySalary = defaultJob.monthlySalary;
      if (_salaryController.text.trim().isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _salaryController.text.trim().isEmpty) {
            _salaryController.text = defaultJob.monthlySalary.toString();
          }
        });
      }
    }

    final effectiveValue =
        options.any((o) => o.totalHours == _selectedTotalHours)
        ? _selectedTotalHours
        : (options.isNotEmpty ? options.first.totalHours : null);

    return DropdownButtonFormField<int>(
      initialValue: effectiveValue,
      decoration: _inputDecoration(
        hint: options.isEmpty
            ? 'No hours available'
            : 'Select Hours (e.g. 8, 10)',
        prefixIcon: Icons.schedule_rounded,
      ),
      icon: const Icon(
        Icons.keyboard_arrow_down_rounded,
        color: AppColors.textPrimary,
      ),
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(12),
      validator: (v) => v == null ? 'Please select hours' : null,
      items: options.map((job) {
        return DropdownMenuItem<int>(
          value: job.totalHours,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${job.totalHours} Hours',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        );
      }).toList(),
      onChanged: (newHours) {
        if (newHours == null) return;
        setState(() {
          _selectedTotalHours = newHours;
          final matched = options.where((j) => j.totalHours == newHours);
          if (matched.isNotEmpty) {
            final job = matched.first;
            _minMonthlySalary = job.monthlySalary;
            _salaryController.text = job.monthlySalary.toString();
          }
          _formKey.currentState?.validate();
        });
      },
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    IconData? prefixIcon,
    String? prefixText,
    int errorMaxLines = 3,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: AppColors.hint),
      errorMaxLines: errorMaxLines,
      errorStyle: const TextStyle(
        fontSize: 11,
        height: 1.25,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, size: 18, color: AppColors.hint)
          : null,
      prefixText: prefixText,
      prefixStyle: const TextStyle(
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.info, width: 1.5),
      ),
    );
  }

  Widget _buildSuccessView(BuildContext context, PostJobState state) {
    final jobData = state.response?.data;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.secondary.withValues(alpha: 0.3),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.secondary.withValues(alpha: 0.1),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: AppColors.lightGreen,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.secondary,
                  size: 48,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Job Posted Successfully!',
                style: AppTypography.titleLarge.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                state.response?.message ??
                    'Your job requirement is now active and live for verified drivers.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.hint, fontSize: 13),
              ),
              const SizedBox(height: 20),

              if (jobData != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Job ID',
                            style: TextStyle(
                              color: AppColors.hint,
                              fontSize: 12,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              jobData.jobId,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.info,
                                fontSize: 12,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Role',
                            style: TextStyle(
                              color: AppColors.hint,
                              fontSize: 12,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              jobData.title,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                                fontSize: 12,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Monthly Salary',
                            style: TextStyle(
                              color: AppColors.hint,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '₹${jobData.monthlySalary}/mo',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.secondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Location',
                            style: TextStyle(
                              color: AppColors.hint,
                              fontSize: 12,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              jobData.location,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        context.read<PostJobBloc>().add(
                          const ResetJobPostEvent(),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Post Another'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => context.pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.info,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
