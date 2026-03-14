import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/meal.dart';
import '../datasources/sqlite/database_helper.dart';

class MealRepository {
  final FirebaseFirestore _db;
  final DatabaseHelper _dbHelper;

  MealRepository({FirebaseFirestore? db, DatabaseHelper? dbHelper})
    : _db = db ?? FirebaseFirestore.instance,
      _dbHelper = dbHelper ?? DatabaseHelper();

  // Fetch meals from Firestore for a user
  Future<List<Meal>> fetchMealsFromFirestore(String userId) async {
    final snapshot = await _db
        .collection('meals')
        .where('userId', isEqualTo: userId)
        .get();

    final meals = snapshot.docs.map((doc) {
      return Meal.fromFirestore(doc.id, doc.data());
    }).toList();

    meals.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return meals;
  }

  // Get meals (from cache first, then Firestore if online)
  Future<List<Meal>> getMeals(
    String userId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      // Try to get from cache first
      final cachedMeals = await _dbHelper.getMeals(userId);
      if (cachedMeals.isNotEmpty) {
        return cachedMeals;
      }
    }

    // Fetch from Firestore and cache
    try {
      final meals = await fetchMealsFromFirestore(userId);
      // Clear and refresh only this user's meals.
      await _dbHelper.clearMealsForUser(userId);
      for (final meal in meals) {
        await _dbHelper.saveMeal(meal);
      }
      return meals;
    } catch (e) {
      // If offline and no cache, return cached meals
      return await _dbHelper.getMeals(userId);
    }
  }

  // Add meal — returns the saved Meal with its assigned ID.
  Future<Meal> addMeal(Meal meal) async {
    // Save to Firestore first
    try {
      final docRef = await _db.collection('meals').add(meal.toFirestore());
      final mealWithId = Meal(
        id: docRef.id,
        userId: meal.userId,
        name: meal.name,
        type: meal.type,
        calories: meal.calories,
        timestamp: meal.timestamp,
        photoPath: meal.photoPath,
        isSynced: true,
      );
      await _dbHelper.saveMeal(mealWithId);
      return mealWithId;
    } catch (e) {
      // Offline - save locally with temp ID
      final tempId = DateTime.now().millisecondsSinceEpoch.toString();
      final offlineMeal = Meal(
        id: tempId,
        userId: meal.userId,
        name: meal.name,
        type: meal.type,
        calories: meal.calories,
        timestamp: meal.timestamp,
        photoPath: meal.photoPath,
        isSynced: false,
      );
      await _dbHelper.saveMeal(offlineMeal);
      return offlineMeal;
    }
  }

  // Update meal
  Future<void> updateMeal(Meal meal) async {
    if (meal.id == null) return;

    // Update Firestore
    try {
      await _db.collection('meals').doc(meal.id).update(meal.toFirestore());
      final syncedMeal = meal.copyWith(isSynced: true);
      await _dbHelper.updateMeal(syncedMeal);
    } catch (e) {
      // Offline - update locally
      await _dbHelper.updateMeal(meal);
    }
  }

  // Delete meal
  Future<void> deleteMeal(String mealId) async {
    // Delete from Firestore
    try {
      await _db.collection('meals').doc(mealId).delete();
    } catch (e) {
      // Offline - just mark as deleted or keep locally
    }
    // Always delete from local
    await _dbHelper.deleteMeal(mealId);
  }

  // Sync meals when coming back online
  Future<void> syncMeals(String userId) async {
    try {
      // Get unsynced meals
      final allMeals = await _dbHelper.getMeals(userId);
      final unsyncedMeals = allMeals.where((meal) => !meal.isSynced).toList();

      for (final meal in unsyncedMeals) {
        if (meal.id != null) {
          // Update existing
          await _db.collection('meals').doc(meal.id).set(meal.toFirestore());
          await _dbHelper.updateMeal(meal.copyWith(isSynced: true));
        } else {
          // Add new
          final docRef = await _db.collection('meals').add(meal.toFirestore());
          await _dbHelper.updateMeal(
            meal.copyWith(id: docRef.id, isSynced: true),
          );
        }
      }

      // Refresh from Firestore
      final meals = await fetchMealsFromFirestore(userId);
      await _dbHelper.clearMealsForUser(userId);
      for (final meal in meals) {
        await _dbHelper.saveMeal(meal);
      }
    } catch (e) {
      // Ignore if offline
    }
  }

  Future<void> syncMealsForUsers(List<String> userIds) async {
    for (final userId in userIds) {
      final id = userId.trim();
      if (id.isEmpty) continue;
      await syncMeals(id);
    }
  }
}
