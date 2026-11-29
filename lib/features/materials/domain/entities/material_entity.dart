class MaterialEntity {
  final int id;
  final String name;
  final String catalogScope;
  final double stock;
  final double minimumStock;
  final double pricePerUnit;
  final String unit;
  final String? specification;
  final String? supplier;
  final double? rentalPricePerUnit;
  final double effectivePrice;
  final bool isLowStock;

  const MaterialEntity({
    required this.id,
    required this.name,
    this.catalogScope = 'warehouse',
    required this.stock,
    required this.minimumStock,
    required this.pricePerUnit,
    required this.unit,
    this.specification,
    this.supplier,
    this.rentalPricePerUnit,
    double? effectivePrice,
    bool? isLowStock,
  })  : effectivePrice = effectivePrice ?? pricePerUnit,
        isLowStock = isLowStock ?? (stock <= minimumStock);

  bool get isCritical => stock <= minimumStock;
  bool get isOutOfStock => stock <= 0;
}
