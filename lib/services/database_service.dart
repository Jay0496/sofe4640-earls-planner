import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/food_item.dart';
import '../models/order_plan.dart';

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
      batch.insert('food_items', {
        'name': itemMap['name'] as String,
        'category': itemMap['category'] as String,
        'price': (itemMap['price'] as num).toDouble(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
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

  /// Creates or updates an order plan and its selected items transactionally.
  /// If [planId] is omitted, an existing plan for [planDate] is updated.
  Future<void> saveOrderPlan({
    int? planId,
    required String planDate,
    required double targetCost,
    required Map<int, int> quantitiesByItemId,
    required List<FoodItem> catalog,
  }) async {
    final db = await database;
    final priceById = <int, double>{};
    for (final item in catalog) {
      if (item.id != null) {
        priceById[item.id!] = item.price;
      }
    }

    await db.transaction((txn) async {
      int? idToSave = planId;
      if (idToSave == null) {
        final existing = await txn.query(
          'order_plans',
          columns: ['id'],
          where: 'plan_date = ?',
          whereArgs: [planDate],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          idToSave = existing.first['id'] as int;
        }
      }

      if (idToSave == null) {
        idToSave = await txn.insert('order_plans', {
          'plan_date': planDate,
          'target_cost': targetCost,
        });
      } else {
        final int updated = await txn.update(
          'order_plans',
          {'plan_date': planDate, 'target_cost': targetCost},
          where: 'id = ?',
          whereArgs: [idToSave],
        );
        if (updated == 0) {
          throw StateError('Order plan $idToSave no longer exists.');
        }
        await txn.delete(
          'order_plan_items',
          where: 'plan_id = ?',
          whereArgs: [idToSave],
        );
      }

      final batch = txn.batch();
      quantitiesByItemId.forEach((int foodItemId, int qty) {
        if (qty > 0 && priceById.containsKey(foodItemId)) {
          batch.insert('order_plan_items', {
            'plan_id': idToSave,
            'food_item_id': foodItemId,
            'quantity': qty,
            'unit_price': priceById[foodItemId]!,
          });
        }
      });
      await batch.commit(noResult: true);
    });
  }

  /// Queries a single order plan for [planDate], returning null if none exists.
  Future<OrderPlan?> getOrderPlanByDate(String planDate) async {
    final db = await database;
    final planRows = await db.query(
      'order_plans',
      where: 'plan_date = ?',
      whereArgs: [planDate],
      limit: 1,
    );
    if (planRows.isEmpty) return null;

    final planRow = planRows.first;
    final int planId = planRow['id'] as int;
    final items = await _getItemsForPlan(db, planId);

    return OrderPlan(
      id: planId,
      planDate: planRow['plan_date'] as String,
      targetCost: (planRow['target_cost'] as num).toDouble(),
      items: items,
    );
  }

  /// Fetches all saved order plans ordered by date descending.
  Future<List<OrderPlan>> getAllOrderPlansOrderedDesc() async {
    final db = await database;
    final planRows = await db.query('order_plans', orderBy: 'plan_date DESC');

    final plans = <OrderPlan>[];
    for (final planRow in planRows) {
      final int planId = planRow['id'] as int;
      final items = await _getItemsForPlan(db, planId);
      plans.add(
        OrderPlan(
          id: planId,
          planDate: planRow['plan_date'] as String,
          targetCost: (planRow['target_cost'] as num).toDouble(),
          items: items,
        ),
      );
    }
    return plans;
  }

  /// Loads line items for [planId] joined with menu item names.
  Future<List<OrderPlanItemLine>> _getItemsForPlan(
    Database db,
    int planId,
  ) async {
    final rows = await db.rawQuery(
      '''
      SELECT
        opi.id,
        opi.plan_id,
        opi.food_item_id,
        opi.quantity,
        opi.unit_price,
        COALESCE(fi.name, 'Menu Item #' || opi.food_item_id) AS item_name
      FROM order_plan_items opi
      LEFT JOIN food_items fi ON fi.id = opi.food_item_id
      WHERE opi.plan_id = ?
      ORDER BY opi.id ASC
      ''',
      [planId],
    );

    return rows
        .map(
          (row) => OrderPlanItemLine(
            id: row['id'] as int?,
            planId: row['plan_id'] as int?,
            foodItemId: row['food_item_id'] as int,
            itemName: row['item_name'] as String,
            quantity: row['quantity'] as int,
            unitPrice: (row['unit_price'] as num).toDouble(),
          ),
        )
        .toList();
  }

  /// Inserts a new [FoodItem] and returns its generated row ID.
  Future<int> insertFoodItem(FoodItem item) async {
    final db = await database;
    return db.insert('food_items', {
      'name': item.name.trim(),
      'category': item.category.trim(),
      'price': item.price,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  /// Updates an existing [FoodItem] row by its [FoodItem.id].
  Future<int> updateFoodItem(FoodItem item) async {
    if (item.id == null) {
      throw ArgumentError('Cannot update a FoodItem without an id.');
    }
    final db = await database;
    return db.update(
      'food_items',
      {
        'name': item.name.trim(),
        'category': item.category.trim(),
        'price': item.price,
      },
      where: 'id = ?',
      whereArgs: [item.id],
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Deletes a menu item by [id]. Throws if referenced by an order plan.
  Future<int> deleteFoodItem(int id) async {
    final db = await database;
    return db.delete('food_items', where: 'id = ?', whereArgs: [id]);
  }

  /// Deletes a saved order plan by [planId], cascading to its line items.
  Future<int> deleteOrderPlan(int planId) async {
    final db = await database;
    return db.delete('order_plans', where: 'id = ?', whereArgs: [planId]);
  }
}
