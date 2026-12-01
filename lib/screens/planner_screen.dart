import 'package:material_ui/material_ui.dart';

import '../models/food_item.dart';
import '../models/order_plan.dart';
import '../services/database_service.dart';
import '../theme/earls_theme.dart';
import '../utils/date_formatter.dart';
import 'order_history_screen.dart';

/// Main planner screen for managing menu items, setting a daily target cost,
/// picking a date, selecting budget-capped food items, and saving plans.
class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  final TextEditingController _targetCostController = TextEditingController(
    text: '45.00',
  );

  DateTime _selectedDate = DateTime.now();
  List<FoodItem> _foodItems = const <FoodItem>[];
  final Map<int, int> _selectedQuantities = <int, int>{};
  int? _editingPlanId;

  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;
  String? _budgetWarning;

  @override
  void initState() {
    super.initState();
    _loadFoodItems();
  }

  @override
  void dispose() {
    _targetCostController.dispose();
    super.dispose();
  }

  /// Loads all menu items from SQLite and prunes any removed item IDs.
  Future<void> _loadFoodItems() async {
    try {
      final List<FoodItem> items = await DatabaseService.instance
          .getAllFoodItems();
      final Set<int> validIds = items
          .map((FoodItem item) => item.id)
          .whereType<int>()
          .toSet();
      _selectedQuantities.removeWhere(
        (int itemId, _) => !validIds.contains(itemId),
      );

      if (!mounted) return;
      setState(() {
        _foodItems = items;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.toString();
        _isLoading = false;
      });
    }
  }

  double? get _parsedTargetCost {
    final double? value = double.tryParse(_targetCostController.text.trim());
    if (value == null || value.isNaN || value.isInfinite || value <= 0) {
      return null;
    }
    return value;
  }

  double get _selectedTotal {
    double total = 0;
    for (final FoodItem item in _foodItems) {
      final int? itemId = item.id;
      if (itemId == null) continue;
      final int qty = _selectedQuantities[itemId] ?? 0;
      total += item.price * qty;
    }
    return total;
  }

  Future<void> _pickPlanDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _incrementItem(FoodItem item) {
    final int? itemId = item.id;
    if (itemId == null) return;

    final double? target = _parsedTargetCost;
    if (target == null) {
      _showAlert('Enter a valid positive target cost per day first.');
      return;
    }

    final double projectedTotal = _selectedTotal + item.price;
    if (projectedTotal > target + 0.0001) {
      _showAlert(
        'Cannot add ${item.name} (\$${item.price.toStringAsFixed(2)}): '
        'total (\$${projectedTotal.toStringAsFixed(2)}) would exceed '
        'target cost (\$${target.toStringAsFixed(2)}).',
      );
      return;
    }

    setState(() {
      _selectedQuantities[itemId] = (_selectedQuantities[itemId] ?? 0) + 1;
      _budgetWarning = null;
    });
  }

  void _decrementItem(FoodItem item) {
    final int? itemId = item.id;
    if (itemId == null) return;

    final int currentQty = _selectedQuantities[itemId] ?? 0;
    if (currentQty <= 0) return;

    setState(() {
      if (currentQty == 1) {
        _selectedQuantities.remove(itemId);
      } else {
        _selectedQuantities[itemId] = currentQty - 1;
      }
      _budgetWarning = null;
    });
  }

  /// Opens a dialog to add a new menu item or edit an [existing] food item.
  Future<void> _openFoodItemDialog({FoodItem? existing}) async {
    final TextEditingController nameController = TextEditingController(
      text: existing?.name ?? '',
    );
    final TextEditingController categoryController = TextEditingController(
      text: existing?.category ?? 'Mains',
    );
    final TextEditingController priceController = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(2) : '',
    );
    String? formError;

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null ? 'Add Menu Item' : 'Edit Menu Item',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: 'Item Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: categoryController,
                      decoration: const InputDecoration(labelText: 'Category'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Price (\$)',
                        prefixText: '\$ ',
                      ),
                    ),
                    if (formError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        formError!,
                        style: const TextStyle(
                          color: Color(0xFF93000A),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final String name = nameController.text.trim();
                    final String category = categoryController.text.trim();
                    final double? price = double.tryParse(
                      priceController.text.trim(),
                    );

                    if (name.isEmpty || category.isEmpty) {
                      setDialogState(() {
                        formError = 'Name and category are required.';
                      });
                      return;
                    }
                    if (price == null ||
                        price.isNaN ||
                        price.isInfinite ||
                        price < 0) {
                      setDialogState(() {
                        formError = 'Enter a valid price (0.00 or higher).';
                      });
                      return;
                    }

                    try {
                      if (existing == null) {
                        await DatabaseService.instance.insertFoodItem(
                          FoodItem(
                            name: name,
                            category: category,
                            price: price,
                          ),
                        );
                      } else {
                        await DatabaseService.instance.updateFoodItem(
                          FoodItem(
                            id: existing.id,
                            name: name,
                            category: category,
                            price: price,
                          ),
                        );
                      }
                      if (!dialogContext.mounted) return;
                      Navigator.of(dialogContext).pop(true);
                    } catch (e) {
                      setDialogState(() {
                        formError = 'Could not save item: $e';
                      });
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    categoryController.dispose();
    priceController.dispose();

    if (saved == true) {
      await _loadFoodItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              existing == null ? 'Added menu item.' : 'Updated menu item.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  /// Deletes [item] from SQLite after confirming with the user.
  Future<void> _deleteFoodItem(FoodItem item) async {
    if (item.id == null) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete Menu Item'),
          content: Text('Delete "${item.name}" from the menu?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await DatabaseService.instance.deleteFoodItem(item.id!);
      _selectedQuantities.remove(item.id);
      await _loadFoodItems();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Deleted "${item.name}".'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      _showAlert(
        'Cannot delete "${item.name}" while referenced by a saved order plan.',
      );
    }
  }

  Future<void> _saveOrderPlan() async {
    final double? target = _parsedTargetCost;
    if (target == null) {
      _showAlert('Please enter a valid target cost greater than \$0.00.');
      return;
    }

    final Map<int, int> activeQuantities = <int, int>{};
    _selectedQuantities.forEach((int id, int qty) {
      if (qty > 0) activeQuantities[id] = qty;
    });

    if (activeQuantities.isEmpty) {
      _showAlert('Select at least one food item before saving.');
      return;
    }

    final double total = _selectedTotal;
    if (total > target + 0.0001) {
      _showAlert(
        'Selected total (\$${total.toStringAsFixed(2)}) exceeds target '
        'cost (\$${target.toStringAsFixed(2)}).',
      );
      return;
    }

    final bool isUpdating = _editingPlanId != null;
    final String formattedDate = formatIsoDate(_selectedDate);
    setState(() {
      _isSaving = true;
    });

    try {
      await DatabaseService.instance.saveOrderPlan(
        planId: _editingPlanId,
        planDate: formattedDate,
        targetCost: target,
        quantitiesByItemId: activeQuantities,
        catalog: _foodItems,
      );
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _editingPlanId = null;
        _selectedQuantities.clear();
        _budgetWarning = null;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${isUpdating ? 'Updated' : 'Saved'} order plan for '
              '$formattedDate.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      _showAlert('Could not save order plan: $e');
    }
  }

  void _showAlert(String message) {
    setState(() {
      _budgetWarning = message;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  /// Opens `OrderHistoryScreen` and loads a plan if the user taps Edit.
  Future<void> _openOrderHistory() async {
    final OrderPlan? planToEdit = await Navigator.of(context).push<OrderPlan>(
      MaterialPageRoute<OrderPlan>(builder: (_) => const OrderHistoryScreen()),
    );
    if (planToEdit == null || !mounted) return;

    final DateTime? parsedDate = DateTime.tryParse(planToEdit.planDate);
    final Map<int, int> loadedQuantities = <int, int>{};
    for (final OrderPlanItemLine line in planToEdit.items) {
      if (line.quantity > 0) {
        loadedQuantities[line.foodItemId] = line.quantity;
      }
    }

    setState(() {
      _editingPlanId = planToEdit.id;
      if (parsedDate != null) {
        _selectedDate = parsedDate;
      }
      _targetCostController.text = planToEdit.targetCost.toStringAsFixed(2);
      _selectedQuantities
        ..clear()
        ..addAll(loadedQuantities);
      _budgetWarning = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final double? target = _parsedTargetCost;
    final double total = _selectedTotal;
    final double? remaining = target != null ? (target - total) : null;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Text(
          'Earls',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 24,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: _openOrderHistory,
            icon: const Icon(
              Icons.history,
              size: 18,
              color: EarlsTheme.inkBlack,
            ),
            label: Text('History', style: textTheme.labelLarge),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(child: Text('Error: $_loadError'))
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  color: EarlsTheme.charcoalHeader,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final bool isCompact = constraints.maxWidth < 420;
                          final Widget targetCostField = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Target Cost / Day (\$)',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _targetCostController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                style: const TextStyle(
                                  color: EarlsTheme.inkBlack,
                                ),
                                decoration: const InputDecoration(
                                  hintText: '0.00',
                                  prefixText: '\$ ',
                                ),
                                onChanged: (_) {
                                  setState(() {
                                    _budgetWarning = null;
                                  });
                                },
                              ),
                            ],
                          );
                          final Widget dateButton = OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                              minimumSize: const Size(0, 56),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _pickPlanDate,
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(formatIsoDate(_selectedDate)),
                          );

                          if (isCompact) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                targetCostField,
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: dateButton,
                                ),
                              ],
                            );
                          }

                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(child: targetCostField),
                              const SizedBox(width: 12),
                              dateButton,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Selected Total: \$${total.toStringAsFixed(2)}',
                            style: textTheme.labelLarge?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            remaining != null
                                ? 'Remaining: \$${remaining.toStringAsFixed(2)}'
                                : 'Invalid target cost',
                            style: textTheme.labelLarge?.copyWith(
                              color: remaining != null && remaining >= 0
                                  ? EarlsTheme.hairline
                                  : const Color(0xFFFFB4AB),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: EarlsTheme.pureWhite,
                          foregroundColor: EarlsTheme.inkBlack,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        onPressed: _isSaving ? null : _saveOrderPlan,
                        child: Text(
                          _isSaving
                              ? 'Saving...'
                              : _editingPlanId != null
                              ? 'Update Order Plan'
                              : 'Save Order Plan',
                        ),
                      ),
                      if (_editingPlanId != null) ...[
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: _isSaving
                              ? null
                              : () {
                                  setState(() {
                                    _editingPlanId = null;
                                    _selectedQuantities.clear();
                                    _budgetWarning = null;
                                  });
                                },
                          child: const Text('Cancel editing saved plan'),
                        ),
                      ],
                      if (_budgetWarning != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B1D1A),
                            border: Border.all(color: const Color(0xFFFFB4AB)),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _budgetWarning!,
                            style: const TextStyle(
                              color: Color(0xFFFFDAD6),
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _foodItems.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Menu',
                                    style: textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${_foodItems.length} items available',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: EarlsTheme.bodyGrey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () => _openFoodItemDialog(),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Add item'),
                            ),
                          ],
                        );
                      }

                      final FoodItem item = _foodItems[index - 1];
                      final int qty = item.id != null
                          ? (_selectedQuantities[item.id!] ?? 0)
                          : 0;
                      final Widget itemDetails = Row(
                        children: [
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: const Color(0xFFE7F0EA),
                            child: Icon(
                              Icons.restaurant_outlined,
                              size: 19,
                              color: EarlsTheme.earlsGreen,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: EarlsTheme.inkBlack,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${item.category}  •  '
                                  '\$${item.price.toStringAsFixed(2)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: EarlsTheme.bodyGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                      final Widget quantityControls = Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Remove one',
                            constraints: const BoxConstraints.tightFor(
                              width: 36,
                              height: 36,
                            ),
                            padding: EdgeInsets.zero,
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              size: 20,
                            ),
                            onPressed: qty > 0
                                ? () => _decrementItem(item)
                                : null,
                          ),
                          SizedBox(
                            width: 28,
                            child: Text(
                              '$qty',
                              textAlign: TextAlign.center,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: EarlsTheme.earlsGreen,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Add one',
                            constraints: const BoxConstraints.tightFor(
                              width: 36,
                              height: 36,
                            ),
                            padding: EdgeInsets.zero,
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 20,
                            ),
                            onPressed: () => _incrementItem(item),
                          ),
                        ],
                      );
                      final Widget itemMenu = PopupMenuButton<String>(
                        tooltip: 'Menu item options',
                        onSelected: (String action) {
                          if (action == 'edit') {
                            _openFoodItemDialog(existing: item);
                          } else if (action == 'delete') {
                            _deleteFoodItem(item);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18),
                                SizedBox(width: 10),
                                Text('Edit item'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline, size: 18),
                                SizedBox(width: 10),
                                Text('Delete item'),
                              ],
                            ),
                          ),
                        ],
                      );

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 390) {
                                return Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: itemDetails),
                                        itemMenu,
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: quantityControls,
                                    ),
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: itemDetails),
                                  quantityControls,
                                  itemMenu,
                                ],
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
