/// Bus type (table `type_armadas`, primary key `id`).
class TypeArmada {
  const TypeArmada({
    required this.id,
    required this.name,
    this.ac = false,
    this.tv = false,
    this.toilet = false,
    this.recleaning = false,
    this.charger = false,
    this.wifi = false,
    this.air = false,
    this.snack = false,
    this.fotoBus,
  });

  final int id;

  final String name;

  final bool ac;

  final bool tv;

  final bool toilet;

  final bool recleaning;

  final bool charger;

  final bool wifi;

  final bool air;

  final bool snack;

  final String? fotoBus;

  /// User-facing facility list for the schedule detail screen.
  List<String> get facilities {
    final list = <String>[
      if (ac) 'AC',
      if (tv) 'TV',
      if (toilet) 'Toilet',
      if (wifi) 'WiFi',
      if (charger) 'Charger',
      if (recleaning) 'Recleaning',
      if (air) 'Air Conditioner',
      if (snack) 'Snack',
    ];
    return list;
  }

  factory TypeArmada.fromJson(Map<String, dynamic> json) => TypeArmada(
        id: json['id'] as int? ?? 0,
        name: json['name'] as String? ?? '',
        ac: _asBool(json['ac']),
        tv: _asBool(json['tv']),
        toilet: _asBool(json['toilet']),
        recleaning: _asBool(json['recleaning']),
        charger: _asBool(json['charger']),
        wifi: _asBool(json['wifi']),
        air: _asBool(json['air']),
        snack: _asBool(json['snack']),
        fotoBus: json['foto_bus'] as String?,
      );

  static bool _asBool(dynamic value) => value == true || value == 1;
}
