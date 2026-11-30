import 'package:material_ui/material_ui.dart';
import 'models/food_item.dart';
import 'services/database_service.dart';

void main() {
  runApp(const EarlsOrderApp());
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

/// Preview screen matching the Earls theme and displaying seeded SQLite items.
class EarlsHomePreview extends StatefulWidget {
  const EarlsHomePreview({super.key});

  @override
  State<EarlsHomePreview> createState() => _EarlsHomePreviewState();
}

class _EarlsHomePreviewState extends State<EarlsHomePreview> {
  late final Future<List<FoodItem>> _itemsFuture;

  @override
  void initState() {
    super.initState();
    _itemsFuture = _loadAndVerifySeededItems();
  }

  /// Loads seeded food items from SQLite and prints count for quick verification.
  Future<List<FoodItem>> _loadAndVerifySeededItems() async {
    final items = await DatabaseService.instance.getAllFoodItems();
    debugPrint('Seeded food items count: ${items.length}');
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () {},
        ),
        titleSpacing: 0,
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
          TextButton(
            onPressed: () {},
            child: const Text(
              'Order Planner',
              style: TextStyle(
                color: Color(0xFF1A1A1A),
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFF232220),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              children: [
                Text(
                  'Globally Inspired.\nLocally Adored.',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'SQLite Seeding Verification',
                  style: textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<FoodItem>>(
              future: _itemsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Error loading items: ${snapshot.error}'),
                    ),
                  );
                }

                final items = snapshot.data ?? const <FoodItem>[];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        'SEEDED MENU ITEMS (${items.length})',
                        style: textTheme.titleMedium,
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return Card(
                            child: ListTile(
                              title: Text(item.name),
                              subtitle: Text(item.category),
                              trailing: Text(
                                '\$${item.price.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1A1A1A),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}