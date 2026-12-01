import 'package:material_ui/material_ui.dart';

import '../models/order_plan.dart';
import '../services/database_service.dart';
import '../theme/earls_theme.dart';
import '../utils/date_formatter.dart';

/// Displays saved order plans ordered by date descending, supports
/// looking up a plan by date, and allows editing or deleting saved plans.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  DateTime _queryDate = DateTime.now();
  List<OrderPlan> _plans = const <OrderPlan>[];
  OrderPlan? _queriedPlan;
  bool _hasQueried = false;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  /// Fetches all saved order plans ordered by `plan_date DESC`.
  Future<void> _loadPlans() async {
    try {
      final List<OrderPlan> plans = await DatabaseService.instance
          .getAllOrderPlansOrderedDesc();
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load plans: $e';
        _isLoading = false;
      });
    }
  }

  /// Opens a date picker and queries the database for the chosen date.
  Future<void> _pickAndQueryDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _queryDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;

    setState(() {
      _queryDate = picked;
    });
    await _queryByDate(picked);
  }

  /// Queries SQLite for an order plan matching [date].
  Future<void> _queryByDate(DateTime date) async {
    final String formatted = formatIsoDate(date);
    try {
      final OrderPlan? found = await DatabaseService.instance
          .getOrderPlanByDate(formatted);
      if (!mounted) return;
      setState(() {
        _queryDate = date;
        _queriedPlan = found;
        _hasQueried = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Query failed: $e';
      });
    }
  }

  /// Deletes [plan] from SQLite and refreshes the list and active query.
  Future<void> _deletePlan(OrderPlan plan) async {
    if (plan.id == null) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete order plan?'),
          content: Text(
            'This will permanently remove the saved plan for ${plan.planDate}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep plan'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    try {
      await DatabaseService.instance.deleteOrderPlan(plan.id!);
      final List<OrderPlan> updatedPlans = await DatabaseService.instance
          .getAllOrderPlansOrderedDesc();
      OrderPlan? updatedQuery = _queriedPlan;
      if (_hasQueried) {
        updatedQuery = await DatabaseService.instance.getOrderPlanByDate(
          formatIsoDate(_queryDate),
        );
      }
      if (!mounted) return;
      setState(() {
        _plans = updatedPlans;
        if (_hasQueried) {
          _queriedPlan = updatedQuery;
        }
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Deleted order plan for ${plan.planDate}.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Failed to delete plan: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  /// Sends [plan] back to `PlannerScreen` so it can be edited and re-saved.
  void _editPlan(OrderPlan plan) {
    Navigator.of(context).pop<OrderPlan>(plan);
  }

  Widget _buildPlanCard(OrderPlan plan, TextTheme textTheme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  plan.planDate,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: EarlsTheme.earlsGreen,
                  ),
                ),
                Text(
                  '\$${plan.totalCost.toStringAsFixed(2)} / \$${plan.targetCost.toStringAsFixed(2)}',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: EarlsTheme.inkBlack,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1, color: EarlsTheme.hairline),
            const SizedBox(height: 8),
            ...plan.items.map(
              (OrderPlanItemLine line) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${line.quantity}x ${line.itemName}',
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '\$${line.lineTotal.toStringAsFixed(2)}',
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _editPlan(plan),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  onPressed: () => _deletePlan(plan),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String formattedQueryDate = formatIsoDate(_queryDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Order History',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 22,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(child: Text(_errorMessage!))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('QUERY BY DATE', style: textTheme.titleMedium),
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final Widget dateButton = OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: EarlsTheme.earlsGreen,
                                side: const BorderSide(
                                  color: EarlsTheme.hairline,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: _pickAndQueryDate,
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text('Date: $formattedQueryDate'),
                            );
                            final Widget searchButton = ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                              ),
                              onPressed: () => _queryByDate(_queryDate),
                              icon: const Icon(Icons.search, size: 18),
                              label: const Text('Search'),
                            );

                            if (constraints.maxWidth < 390) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  dateButton,
                                  const SizedBox(height: 8),
                                  searchButton,
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: dateButton),
                                const SizedBox(width: 10),
                                searchButton,
                              ],
                            );
                          },
                        ),
                        if (_hasQueried) ...[
                          const SizedBox(height: 12),
                          const Divider(height: 1, color: EarlsTheme.hairline),
                          const SizedBox(height: 12),
                          if (_queriedPlan == null)
                            Text(
                              'No order plan found for $formattedQueryDate.',
                              style: textTheme.bodyMedium,
                            )
                          else
                            _buildPlanCard(_queriedPlan!, textTheme),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'SAVED PLANS (NEWEST FIRST)',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                if (_plans.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        'No order plans saved yet.',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  ..._plans.map(
                    (OrderPlan plan) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildPlanCard(plan, textTheme),
                    ),
                  ),
              ],
            ),
    );
  }
}
