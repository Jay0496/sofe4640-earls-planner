/// Represents a single food item line within a saved order plan.
class OrderPlanItemLine {
  final int? id;
  final int? planId;
  final int foodItemId;
  final String itemName;
  final int quantity;
  final double unitPrice;

  const OrderPlanItemLine({
    this.id,
    this.planId,
    required this.foodItemId,
    required this.itemName,
    required this.quantity,
    required this.unitPrice,
  });

  double get lineTotal => unitPrice * quantity;
}

/// Represents a daily order plan stored in `order_plans` with its line items.
class OrderPlan {
  final int? id;
  final String planDate;
  final double targetCost;
  final List<OrderPlanItemLine> items;

  const OrderPlan({
    this.id,
    required this.planDate,
    required this.targetCost,
    this.items = const <OrderPlanItemLine>[],
  });

  double get totalCost =>
      items.fold(0.0, (double sum, OrderPlanItemLine line) => sum + line.lineTotal);
}