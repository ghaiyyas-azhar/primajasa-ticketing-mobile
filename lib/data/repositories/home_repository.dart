import '../../core/api_client.dart';
import '../models/booking.dart';
import '../models/lokasi.dart';
import '../models/paginated.dart';
import '../models/schedule.dart';
import '../models/voucher.dart';

/// Payload of `GET /api/customer/home`.
class HomeData {
  const HomeData({
    required this.popularRoutes,
    required this.activeVouchers,
    required this.locations,
    required this.recentBooking,
  });

  final Paginated<Schedule> popularRoutes;

  final Paginated<Voucher> activeVouchers;

  final Paginated<Lokasi> locations;

  final Paginated<Booking> recentBooking;
}

class HomeRepository {
  HomeRepository(this._client);

  final ApiClient _client;

  Future<HomeData> fetch() async {
    final data = await _client.get('/customer/home');
    final map = data as Map<String, dynamic>;
    return HomeData(
      popularRoutes: Paginated.fromJson(
        _asMap(map['popular_routes']),
        Schedule.fromJson,
      ),
      activeVouchers: Paginated.fromJson(
        _asMap(map['active_vouchers']),
        Voucher.fromJson,
      ),
      locations: Paginated.fromJson(
        _asMap(map['locations']),
        Lokasi.fromJson,
      ),
      recentBooking: Paginated.fromJson(
        _asMap(map['recent_booking']),
        Booking.fromJson,
      ),
    );
  }

  Map<String, dynamic> _asMap(dynamic value) =>
      value is Map<String, dynamic> ? value : const {};
}
