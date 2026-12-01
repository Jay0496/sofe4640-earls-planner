import 'package:material_ui/material_ui.dart';
import 'models/food_item.dart';
import 'models/order_plan.dart';
import 'services/database_service.dart';

void main() {
  runApp(const EarlsOrderApp());
}

/// Formats a [DateTime] into an ISO calendar string (`YYYY-MM-DD`).
String _formatDate(DateTime date) {
  final String year = date.year.toString().padLeft(4, '0');
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Root widget configuring the Earls app title and theme.
class EarlsOrderApp extends StatelessWidget {
  const EarlsOrderApp({super.key});

  static const Color _inkBlack = Color(0xFF1A1A1A);
  static const Color _bodyGrey = Color(0xFF4A4A48);
  static const Color _pureWhite = Color(0xFFFFFFFF);
  static const Color _stoneSection = Color(0xFFECEBE7);
  static const Color _hairline = Color(0xFFDCDAD5);
  static const Color _warmAccent = Color(0xFF2B2B29);

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: _inkBlack,
      brightness: Brightness.light,
      primary: _inkBlack,
      onPrimary: _pureWhite,
      secondary: _warmAccent,
      onSecondary: _pureWhite,
      surface: _pureWhite,
      onSurface: _inkBlack,
    );

    const TextTheme editorialTextTheme = TextTheme(
      headlineMedium: TextStyle(
        fontFamily: 'Georgia',
        fontSize: 26,
        fontWeight: FontWeight.w500,
        height: 1.25,
        color: _inkBlack,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Georgia',
        fontSize: 22,
        fontWeight: FontWeight.w500,
        color: _inkBlack,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.8,
        color: _inkBlack,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: _bodyGrey,
      ),
      labelLarge: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: _inkBlack,
      ),
    );

    return MaterialApp(
      title: 'Earls',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _stoneSection,
        textTheme: editorialTextTheme,
        appBarTheme: const AppBarTheme(
          backgroundColor: _pureWhite,
          foregroundColor: _inkBlack,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          shape: Border(
            bottom: BorderSide(color: _hairline, width: 1),
          ),
        ),
        cardTheme: CardThemeData(
          color: _pureWhite,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(2),
            side: const BorderSide(color: _hairline, width: 1),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: _inkBlack,
            foregroundColor: _pureWhite,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _pureWhite,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(2),
            borderSide: const BorderSide(color: _hairline),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(2),
            borderSide: const BorderSide(color: _hairline),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(2),
            borderSide: const BorderSide(color: _inkBlack, width: 1.2),
          ),
        ),
      ),
      home: const EarlsHomePreview(),
    );
  }
}

/// Order planner screen supporting budget-capped item selection, saving plans,
/// querying plans by date, and viewing saved plans ordered by date descending.
class EarlsHomePreview extends StatefulWidget {
  const EarlsHomePreview({super.key});

  @override
  State<EarlsHomePreview> createState() => _EarlsHomePreviewState();
}

class _EarlsHomePreviewState extends State<EarlsHomePreview> {
  final TextEditingController _targetCostController =
  TextEditingController(text: '45.00');

  DateTime _selectedDate = DateTime.now();
  DateTime _queryDate = DateTime.now();

  List<FoodItem> _foodItems = const <FoodItem>[];
  final Map<int, int> _selectedQuantities = <int, int>{};

  List<OrderPlan> _savedPlans = const <OrderPlan>[];
  OrderPlan? _queriedPlan;
  bool _hasQueried = false;

  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;
  String? _budgetWarning;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _targetCostController.dispose();
    super.dispose();
  }

  /// Loads seeded menu items and existing saved order plans from SQLite.
  Future<void> _loadInitialData() async {
    try {
      final items = await DatabaseService.instance.getAllFoodItems();
      final plans = await DatabaseService.instance.getAllOrderPlansOrderedDesc();
      if (!mounted) return;
      setState(() {
        _foodItems = items;
        _savedPlans = plans;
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

  /// Refreshes the descending list of order plans and active query result.
  Future<void> _refreshPlansData() async {
    final plans = await DatabaseService.instance.getAllOrderPlansOrderedDesc();
    OrderPlan? updatedQuery;
    if (_hasQueried) {
      updatedQuery = await DatabaseService.instance.getOrderPlanByDate(
        _formatDate(_queryDate),
      );
    }
    if (!mounted) return;
    setState(() {
      _savedPlans = plans;
      if (_hasQueried) {
        _queriedPlan = updatedQuery;
      }
    });
  }

  /// Parses the daily target cost from the input field, or null if invalid.
  double? get _parsedTargetCost {
    final double? value = double.tryParse(_targetCostController.text.trim());
    if (value == null || value.isNaN || value.isInfinite || value <= 0) {
      return null;
    }
    return value;
  }

  /// Calculates the total cost of all currently selected food items.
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

  /// Opens Flutter's date picker for the order plan date.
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

  /// Opens Flutter's date picker for querying a saved order plan by date.
  Future<void> _pickQueryDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _queryDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _queryDate = picked;
      });
      await _queryOrderPlanForDate(picked);
    }
  }

  /// Queries SQLite for an order plan matching [date].
  Future<void> _queryOrderPlanForDate(DateTime date) async {
    final String formatted = _formatDate(date);
    final OrderPlan? found =
    await DatabaseService.instance.getOrderPlanByDate(formatted);
    if (!mounted) return;
    setState(() {
      _queryDate = date;
      _queriedPlan = found;
      _hasQueried = true;
    });
  }

  /// Adds one unit of [item] if doing so does not exceed the target cost.
  void _incrementItem(FoodItem item) {
    final int? itemId = item.id;
    if (itemId == null) return;

    final double? target = _parsedTargetCost;
    if (target == null) {
      _showBudgetAlert('Enter a valid positive target cost per day first.');
      return;
    }

    final double projectedTotal = _selectedTotal + item.price;
    if (projectedTotal > target + 0.0001) {
      final String message =
          'Cannot add ${item.name} (\$${item.price.toStringAsFixed(2)}): '
          'total (\$${projectedTotal.toStringAsFixed(2)}) would exceed '
          'target cost (\$${target.toStringAsFixed(2)}).';
      _showBudgetAlert(message);
      return;
    }

    setState(() {
      _selectedQuantities[itemId] = (_selectedQuantities[itemId] ?? 0) + 1;
      _budgetWarning = null;
    });
  }

  /// Decrements or removes one unit of [item] from the current selection.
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

  /// Validates and saves the current order plan into SQLite.
  Future<void> _saveCurrentOrderPlan() async {
    final double? target = _parsedTargetCost;
    if (target == null) {
      _showBudgetAlert('Please enter a valid target cost greater than \$0.00.');
      return;
    }

    final Map<int, int> activeQuantities = <int, int>{};
    _selectedQuantities.forEach((int id, int qty) {
      if (qty > 0) activeQuantities[id] = qty;
    });

    if (activeQuantities.isEmpty) {
      _showBudgetAlert('Select at least one food item before saving an order plan.');
      return;
    }

    final double total = _selectedTotal;
    if (total > target + 0.0001) {
      _showBudgetAlert(
        'Selected total (\$${total.toStringAsFixed(2)}) exceeds target cost '
            '(\$${target.toStringAsFixed(2)}).',
      );
      return;
    }

    final String formattedDate = _formatDate(_selectedDate);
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
      await _refreshPlansData();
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
      _showBudgetAlert('Failed to save order plan: $e');
    }
  }

  /// Displays a clear inline warning and SnackBar when validation/budget blocks an action.
  void _showBudgetAlert(String message) {
    setState(() {
      _budgetWarning = message;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// Builds the date query card showing either a matching plan or a not-found state.
  Widget _buildDateQuerySection(TextTheme textTheme) {
    final String queryFormatted = _formatDate(_queryDate);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('QUERY BY DATE', style: textTheme.titleMedium),
                OutlinedButton.icon(
                  onPressed: _pickQueryDate,
                  icon: const Icon(Icons.search, size: 16),
                  label: Text(queryFormatted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () => _queryOrderPlanForDate(_queryDate),
              child: Text('Find Order Plan for $queryFormatted'),
            ),
            if (_hasQueried) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              if (_queriedPlan == null)
                Text(
                  'No order plan found for $queryFormatted.',
                  style: textTheme.bodyMedium,
                )
              else
                _buildOrderPlanSummary(_queriedPlan!, textTheme),
            ],
          ],
        ),
      ),
    );
  }

  /// Renders a single [OrderPlan] with its date, budget, total, and line items.
  Widget _buildOrderPlanSummary(OrderPlan plan, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              plan.planDate,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: Color(0xFF1A1A1A),
              ),
            ),
            Text(
              'Total: \$${plan.totalCost.toStringAsFixed(2)} / Target: \$${plan.targetCost.toStringAsFixed(2)}',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1A1A1A),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...plan.items.map(
              (OrderPlanItemLine line) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${line.quantity}x ${line.itemName}',
                  style: textTheme.bodyMedium,
                ),
                Text(
                  '\$${line.lineTotal.toStringAsFixed(2)}',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Builds the list of all saved order plans ordered by date descending.
  Widget _buildSavedPlansSection(TextTheme textTheme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'SAVED ORDER PLANS (NEWEST FIRST)',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            if (_savedPlans.isEmpty)
              Text(
                'No order plans saved yet.',
                style: textTheme.bodyMedium,
              )
            else
              ...List<Widget>.generate(_savedPlans.length, (int i) {
                final OrderPlan plan = _savedPlans[i];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (i > 0) const Divider(height: 18),
                    _buildOrderPlanSummary(plan, textTheme),
                  ],
                );
              }),
          ],
        ),
      ),
    );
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
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                'DAILY PLANNER',
                style: textTheme.labelLarge?.copyWith(letterSpacing: 1.2),
              ),
            ),
          ),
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
            color: const Color(0xFF232220),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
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
                            style: const TextStyle(color: Colors.black),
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
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      onPressed: _pickPlanDate,
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(_formatDate(_selectedDate)),
                    ),
                  ],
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
                            ? const Color(0xFFDCDAD5)
                            : const Color(0xFFFFB4AB),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1A1A1A),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: _isSaving ? null : _saveCurrentOrderPlan,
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
                      border: Border.all(
                        color: const Color(0xFFFFB4AB),
                      ),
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
              itemCount: _foodItems.length + 2,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index < _foodItems.length) {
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
                            icon: const Icon(
                              Icons.remove_circle_outline,
                            ),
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
                }

                if (index == _foodItems.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _buildDateQuerySection(textTheme),
                  );
                }

                return _buildSavedPlansSection(textTheme);
              },
            ),
          ),
        ],
      ),
    );
  }
}