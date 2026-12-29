import 'package:equatable/equatable.dart';

class JobPostDataEntity extends Equatable {
  final String id;
  final String jobId;
  final String title;
  final int monthlySalary;
  final String joiningDate;
  final String description;
  final String location;
  final String jobType;
  final String status;
  final double paymentAmount;
  final String? razorpayOrderId;
  final String? createdAt;

  const JobPostDataEntity({
    required this.id,
    required this.jobId,
    required this.title,
    required this.monthlySalary,
    required this.joiningDate,
    required this.description,
    required this.location,
    required this.jobType,
    required this.status,
    required this.paymentAmount,
    this.razorpayOrderId,
    this.createdAt,
  });

  factory JobPostDataEntity.fromJson(Map<String, dynamic> json) {
    final String? orderId =
        json['razorpayOrderId']?.toString() ??
        json['orderId']?.toString() ??
        (json['razorpayOrder'] is Map
            ? json['razorpayOrder']['id']?.toString()
            : null) ??
        (json['order'] is Map ? json['order']['id']?.toString() : null);

    return JobPostDataEntity(
      id: json['_id']?.toString() ?? json['id']?.toString() ?? '',
      jobId: json['jobId']?.toString() ??
          json['_id']?.toString() ??
          'JOB-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      title: json['title']?.toString() ?? '',
      monthlySalary: (json['monthlySalary'] as num?)?.toInt() ?? 0,
      joiningDate: json['joiningDate']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      jobType: json['jobType']?.toString() ?? 'full_time',
      status: json['status']?.toString() ?? 'active',
      paymentAmount: (json['paymentAmount'] as num?)?.toDouble() ?? 0.0,
      razorpayOrderId: orderId,
      createdAt: json['createdAt']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        jobId,
        title,
        monthlySalary,
        joiningDate,
        description,
        location,
        jobType,
        status,
        paymentAmount,
        razorpayOrderId,
        createdAt,
      ];
}

class JobPostResponseEntity extends Equatable {
  final bool success;
  final String message;
  final JobPostDataEntity? data;

  const JobPostResponseEntity({
    required this.success,
    required this.message,
    this.data,
  });

  factory JobPostResponseEntity.fromJson(Map<String, dynamic> json) {
    JobPostDataEntity? jobData;
    Map<String, dynamic>? rawMap;
    if (json['data'] != null && json['data'] is Map<String, dynamic>) {
      rawMap = Map<String, dynamic>.from(json['data'] as Map<String, dynamic>);
    } else if (json['job'] != null && json['job'] is Map<String, dynamic>) {
      rawMap = Map<String, dynamic>.from(json['job'] as Map<String, dynamic>);
    }
    if (rawMap != null) {
      rawMap['razorpayOrderId'] ??= json['razorpayOrderId'];
      rawMap['orderId'] ??= json['orderId'];
      rawMap['razorpayOrder'] ??= json['razorpayOrder'];
      rawMap['order'] ??= json['order'];
      jobData = JobPostDataEntity.fromJson(rawMap);
    }

    return JobPostResponseEntity(
      success: json['success'] == true || json['status'] == 'success',
      message: json['message']?.toString() ?? 'Job posted successfully!',
      data: jobData,
    );
  }

  @override
  List<Object?> get props => [success, message, data];
}

