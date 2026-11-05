class Part {
  Part({
    required this.id,
    required this.name,
    required this.sku,
    required this.costPrice,
    required this.salePrice,
    required this.stock,
    required this.minimumStock,
  });

  final String id;
  String name;
  String sku;
  double costPrice;
  double salePrice;
  int stock;
  int minimumStock;

  bool get isLowStock => stock <= minimumStock;
}
