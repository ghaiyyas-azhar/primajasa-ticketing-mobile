import 'armada.dart';
import 'rute.dart';

/// Schedule (table `schedules`, primary key `schedule_id`).
class Schedule {
  const Schedule({
    required this.scheduleId,
    required this.routeId,
    required this.armadaId,
    required this.departureTime,
    required this.arrivalTime,
    required this.ticketPrice,
    required this.totalSeats,
    required this.availableSeats,
    required this.status,
    this.route,
    this.armada,
  });

  final int scheduleId;

  final int routeId;

  final int armadaId;

  final DateTime? departureTime;

  final DateTime? arrivalTime;

  final double ticketPrice;

  final int totalSeats;

  final int availableSeats;

  final String status;

  final Rute? route;

  final Armada? armada;

  String get originLabel => route?.originLabel ?? 'Asal';

  String get destinationLabel => route?.destinationLabel ?? 'Tujuan';

  bool get isActive => status == 'active';

  factory Schedule.fromJson(Map<String, dynamic> json) {
    final route = json['route'];
    final armada = json['armada'];
    return Schedule(
      scheduleId: json['schedule_id'] as int? ?? 0,
      routeId: json['route_id'] as int? ?? 0,
      armadaId: json['armada_id'] as int? ?? 0,
      departureTime: _date(json['departure_time']),
      arrivalTime: _date(json['arrival_time']),
      ticketPrice: _asDouble(json['ticket_price']),
      totalSeats: json['total_seats'] as int? ?? 0,
      availableSeats: json['available_seats'] as int? ?? 0,
      status: json['status'] as String? ?? '',
      route: route is Map<String, dynamic> ? Rute.fromJson(route) : null,
      armada: armada is Map<String, dynamic> ? Armada.fromJson(armada) : null,
    );
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse('$value')?.toLocal();
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }
}
