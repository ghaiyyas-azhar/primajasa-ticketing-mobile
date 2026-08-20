/// Location (table `lokasi`, primary key `location_id`).
class Lokasi {
  const Lokasi({
    required this.locationId,
    required this.locationName,
    required this.locationType,
    this.city,
    this.address,
    this.latitude,
    this.longitude,
  });

  final int locationId;

  final String locationName;

  final String locationType;

  final String? city;

  final String? address;

  final double? latitude;

  final double? longitude;

  String get subtitle {
    final parts = <String>[
      if (city != null && city!.isNotEmpty) city!,
      if (locationType.isNotEmpty) locationType,
    ];
    return parts.join(' · ');
  }

  factory Lokasi.fromJson(Map<String, dynamic> json) => Lokasi(
        locationId: json['location_id'] as int? ?? 0,
        locationName: json['location_name'] as String? ?? '',
        locationType: json['location_type'] as String? ?? '',
        city: json['city'] as String?,
        address: json['address'] as String?,
        latitude: _asDouble(json['latitude']),
        longitude: _asDouble(json['longitude']),
      );

  static double? _asDouble(dynamic value) {
    if (value == null) return null;
    return double.tryParse('$value');
  }
}
