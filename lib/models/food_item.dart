/// Represents a single menu item stored in the `food_items` table.
class FoodItem {
  final int? id;
  final String name;
  final String category;
  final double price;

  const FoodItem({
    this.id,
    required this.name,
    required this.category,
    required this.price,
  });

  factory FoodItem.fromMap(Map<String, dynamic> map) {
    return FoodItem(
      id: map['id'] as int?,
      name: map['name'] as String,
      category: map['category'] as String,
      price: (map['price'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'category': category,
      'price': price,
    };
  }
}