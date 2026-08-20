import 'type_armada.dart';

/// Bus (table `armada`, primary key `armada_id`).
class Armada {
  const Armada({
    required this.armadaId,
    required this.typeArmadaId,
    required this.licensePlate,
    required this.capacity,
    this.typeArmada,
  });

  final int armadaId;

  final int typeArmadaId;

  final String licensePlate;

  final int capacity;

  final TypeArmada? typeArmada;

  String get label => typeArmada?.name ?? licensePlate;

  factory Armada.fromJson(Map<String, dynamic> json) {
    final type = json['type_armada'];
    return Armada(
      armadaId: json['armada_id'] as int? ?? 0,
      typeArmadaId: json['type_armada_id'] as int? ?? 0,
      licensePlate: json['license_plate'] as String? ?? '',
      capacity: json['capacity'] as int? ?? 0,
      typeArmada: type is Map<String, dynamic>
          ? TypeArmada.fromJson(type)
          : null,
    );
  }
}
