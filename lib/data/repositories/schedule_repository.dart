import '../../core/api_client.dart';
import '../models/lokasi.dart';
import '../models/paginated.dart';
import '../models/rute.dart';
import '../models/schedule.dart';
import '../models/seat.dart';

/// `GET /api/customer/schedules/*`, `routes/*`, `locations/*`.
class ScheduleRepository {
  ScheduleRepository(this._client);

  final ApiClient _client;

  /// `GET /schedules` — filter by route origin/destination + departure date.
  Future<Paginated<Schedule>> search({
    int? originLocationId,
    int? destinationLocationId,
    String? departureDate,
    int perPage = 10,
    int page = 1,
  }) async {
    final query = <String, dynamic>{
      'per_page': perPage,
      'page': page,
      if (originLocationId != null && originLocationId > 0)
        'origin_location_id': originLocationId,
      if (destinationLocationId != null && destinationLocationId > 0)
        'destination_location_id': destinationLocationId,
      if (departureDate != null && departureDate.isNotEmpty)
        'departure_date': departureDate,
    };
    final data = await _client.get('/customer/schedules', query: query);
    return Paginated.fromJson(
      data as Map<String, dynamic>,
      Schedule.fromJson,
    );
  }

  /// `GET /schedules/{schedule}` — detail with route + armada relations.
  Future<Schedule> detail(int scheduleId) async {
    final data = await _client.get('/customer/schedules/$scheduleId');
    return Schedule.fromJson(data as Map<String, dynamic>);
  }

  /// `GET /schedules/{schedule}/seat-map` — every seat of the schedule.
  Future<List<Seat>> seatMap(int scheduleId) async {
    final data = await _client.get(
      '/customer/schedules/$scheduleId/seat-map',
    );
    return _seatList(data);
  }

  /// `GET /schedules/{schedule}/available-seats` — seats currently available.
  Future<List<Seat>> availableSeats(int scheduleId) async {
    final data = await _client.get(
      '/customer/schedules/$scheduleId/available-seats',
    );
    return _seatList(data);
  }

  List<Seat> _seatList(dynamic data) {
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(Seat.fromJson)
        .toList();
  }

  /// `GET /locations` — filterable location list.
  Future<Paginated<Lokasi>> locations({
    String? search,
    String? locationType,
    int perPage = 20,
  }) async {
    final data = await _client.get('/customer/locations', query: {
      'per_page': perPage,
      if (search != null && search.isNotEmpty) 'search': search,
      if (locationType != null && locationType.isNotEmpty)
        'location_type': locationType,
    });
    return Paginated.fromJson(
      data as Map<String, dynamic>,
      Lokasi.fromJson,
    );
  }

  /// `GET /routes` — filterable route list.
  Future<Paginated<Rute>> routes({
    int? originLocationId,
    int? destinationLocationId,
    int perPage = 20,
  }) async {
    final data = await _client.get('/customer/routes', query: {
      'per_page': perPage,
      if (originLocationId != null && originLocationId > 0)
        'origin_location_id': originLocationId,
      if (destinationLocationId != null && destinationLocationId > 0)
        'destination_location_id': destinationLocationId,
    });
    return Paginated.fromJson(
      data as Map<String, dynamic>,
      Rute.fromJson,
    );
  }
}
