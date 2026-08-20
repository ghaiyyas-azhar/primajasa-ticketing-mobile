import 'lokasi.dart';

/// Route (table `rute`, primary key `route_id`).
class Rute {
  const Rute({
    required this.routeId,
    required this.routeName,
    required this.originLocationId,
    required this.destinationLocationId,
    this.serviceClass,
    this.basePrice,
    this.estimatedDuration,
    this.origin,
    this.destination,
  });

  final int routeId;

  final String routeName;

  final int originLocationId;

  final int destinationLocationId;

  final String? serviceClass;

  final double? basePrice;

  final int? estimatedDuration;
  final Lokasi? origin;

  final Lokasi? destination;

  String get originLabel => origin?.locationName ?? 'Asal';

  String get destinationLabel => destination?.locationName ?? 'Tujuan';

  factory Rute.fromJson(Map<String, dynamic> json) {
    final origin = json['origin'];
    final destination = json['destination'];
    return Rute(
      routeId: json['route_id'] as int? ?? 0,
      routeName: json['route_name'] as String? ?? '',
      originLocationId: json['origin_location_id'] as int? ?? 0,
      destinationLocationId: json['destination_location_id'] as int? ?? 0,
      serviceClass: json['service_class'] as String?,
      basePrice: _asDouble(json['base_price']),
      estimatedDuration: json['estimated_duration'] as int?,
      origin: origin is Map<String, dynamic>
          ? Lokasi.fromJson(origin)
          : null,
      destination: destination is Map<String, dynamic>
          ? Lokasi.fromJson(destination)
          : null,
    );
  }

  static double? _asDouble(dynamic value) {
    if (value == null) return null;
    return double.tryParse('$value');
  }
}
