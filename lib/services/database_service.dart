import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/food_item.dart';

/// Singleton SQLite helper managing schema creation, JSON seeding, and queries.
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  static const String _dbName = 'earls_planner.db';
  static const int _dbVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Opens the SQLite database and creates/seeds tables on first run.
  Future<Database> _initDatabase() async {
    final String dbPath = await getDatabasesPath();
    final String path = join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (Database db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  /// Creates tables and seeds initial food items from `assets/menu_seed.json`.
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE food_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL,
        price REAL NOT NULL CHECK (price >= 0)
      )
    ''');

    await db.execute('''
      CREATE TABLE order_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_date TEXT NOT NULL UNIQUE,
        target_cost REAL NOT NULL CHECK (target_cost >= 0)
      )
    ''');

    await db.execute('''
      CREATE TABLE order_plan_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL,
        food_item_id INTEGER NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity > 0),
        unit_price REAL NOT NULL CHECK (unit_price >= 0),
        FOREIGN KEY (plan_id) REFERENCES order_plans (id) ON DELETE CASCADE,
        FOREIGN KEY (food_item_id) REFERENCES food_items (id) ON DELETE RESTRICT
      )
    ''');

    await _seedFoodItemsFromJson(db);
  }

  /// Reads the JSON asset and inserts initial food items using a batch.
  Future<void> _seedFoodItemsFromJson(Database db) async {
    final String rawJson = await rootBundle.loadString('assets/menu_seed.json');
    final List<dynamic> decodedList = jsonDecode(rawJson) as List<dynamic>;
    final Batch batch = db.batch();

    for (final dynamic entry in decodedList) {
      final Map<String, dynamic> itemMap = entry as Map<String, dynamic>;
      batch.insert(
        'food_items',
        {
          'name': itemMap['name'] as String,
          'category': itemMap['category'] as String,
          'price': (itemMap['price'] as num).toDouble(),
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await batch.commit(noResult: true);
  }

  /// Fetches all food items ordered by category and name.
  Future<List<FoodItem>> getAllFoodItems() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT id, name, category, price FROM food_items ORDER BY category ASC, name ASC',
    );
    final items = <FoodItem>[];
    for (final row in rows) {
      items.add(FoodItem.fromMap(Map<String, dynamic>.from(row)));
    }
    return items;
  }
}