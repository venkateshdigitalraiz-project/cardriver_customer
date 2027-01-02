import '../cache/charges_cache.dart';

class ApiEndpoints {
  // current Live2 Host https://drivonix.co.in
  // current Test Host  http://192.168.0.116:3000
  // static const String _host = 'http://192.168.0.161:3000';
  // static const String _host = 'http://192.168.0.116:3000';

  static const String _host = 'https://drivonix.co.in';
  static const String baseUrl = '$_host/api';

  // Dynamic Google Maps / Places API Key from GET /api/common/charges
  static const String _fallbackGoogleApiKey =
      'AIzaSyDvjufL6vVnwEuCwfwOigSjZXBHL6VbFJc';
  static String get googleApiKey {
    final dynamicKey = ChargesCache.instance.charges?.googleMapKey.trim() ?? '';
    return dynamicKey.isNotEmpty ? dynamicKey : _fallbackGoogleApiKey;
  }

  // User Authentication
  static const String login = '$baseUrl/user/login';
  static const String verifyOtp = '$baseUrl/user/verify-otp';
  static const String register = '$baseUrl/user/register';

  // Booking & Jobs
  static const String driverBooking = '$baseUrl/user/driver-booking';
  static const String verifyDriverBookingPayment =
      '$driverBooking/verify-payment';
  static String cancelDriverBooking(String bookingId) =>
      '$driverBooking/$bookingId';
  static const String driverBookingReview = '$baseUrl/driver/bookings/review';
  static const String userJobs = '$baseUrl/user/jobs';
  static const String verifyUserJobPayment = '$userJobs/verify-payment';
  static const String driverJob = '$baseUrl/user/driver-job';
  static const String valetBooking = '$baseUrl/user/valet-booking';
  static const String verifyValetBookingPayment =
      '$valetBooking/verify-payment';
  static const String charges = '$baseUrl/common/charges';

  // Profile & Home
  static const String profile = '$baseUrl/user/profile';
  static const String userHome = '$baseUrl/user/home';
  static const String userWallet = '$baseUrl/user/wallet';
  static const String driverSupport = '$baseUrl/user/support';
  static const String userSupportMessages = '$driverSupport/messages';

  // Settings & Banners
  static const String settings = '$baseUrl/user/settings';
  static const String serverBaseUrl = _host;
  static const String shareLink =
      'https://play.google.com/store/apps/details?id=com.drivonix.user';
  static String referralShareLink(String code) => code.isNotEmpty
      ? '$shareLink&referrer=${Uri.encodeComponent(code)}'
      : shareLink;

  /// Helper to convert relative server paths (like /uploads/xyz.jpg) to full URLs
  static String resolveImageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return '$serverBaseUrl$cleanPath';
  }
}
