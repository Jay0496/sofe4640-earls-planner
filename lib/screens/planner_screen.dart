import 'package:material_ui/material_ui.dart';

import '../models/food_item.dart';
import '../services/database_service.dart';
import '../theme/earls_theme.dart';
import '../utils/date_formatter.dart';
import 'order_history_screen.dart';

/// Main planner screen for setting a daily target cost, picking a date,
/// selecting budget-capped food items, and saving order plans.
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

  Future<void> _loadFoodItems() async {
    try {
      final List<FoodItem> items = await DatabaseService.instance
          .getAllFoodItems();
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

    final String formattedDate = formatIsoDate(_selectedDate);
    setState(() {
      _isSaving = true;
    });

    try {
      await DatabaseService.instance.saveOrderPlan(
        planDate: formattedDate,
        targetCost: target,
        quantitiesByItemId: activeQuantities,
        catalog: _foodItems,
      );
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _selectedQuantities.clear();
        _budgetWarning = null;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Saved order plan for $formattedDate.'),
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

  void _openOrderHistory() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const OrderHistoryScreen()));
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
                                borderRadius: BorderRadius.circular(2),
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                          _isSaving ? 'Saving...' : 'Save Order Plan',
                        ),
                      ),
                      if (_budgetWarning != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B1D1A),
                            border: Border.all(color: const Color(0xFFFFB4AB)),
                            borderRadius: BorderRadius.circular(2),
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
                    itemCount: _foodItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final FoodItem item = _foodItems[index];
                      final int qty = item.id != null
                          ? (_selectedQuantities[item.id!] ?? 0)
                          : 0;

                      return Card(
                        child: ListTile(
                          title: Text(item.name),
                          subtitle: Text(
                            '${item.category} • \$${item.price.toStringAsFixed(2)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: qty > 0
                                    ? () => _decrementItem(item)
                                    : null,
                              ),
                              SizedBox(
                                width: 24,
                                child: Text(
                                  '$qty',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => _incrementItem(item),
                              ),
                            ],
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
