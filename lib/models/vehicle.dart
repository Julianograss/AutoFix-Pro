class Vehicle {
  Vehicle({
    required this.id,
    required this.clientId,
    required this.plate,
    required this.brand,
    required this.model,
    required this.year,
    required this.kilometers,
  });

  final String id;
  String clientId;
  String plate;
  String brand;
  String model;
  int year;
  int kilometers;

  String get displayName => '$brand $model ($year)';
}
