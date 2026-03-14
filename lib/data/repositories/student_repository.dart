import '../datasources/sqlite/database_helper.dart';
import '../models/meal.dart';
import '../models/user.dart';

/// Repository for student-facing data queries used by dashboards,
/// profile pages, and the teacher's student-overview screen.
///
/// Provides a single, consistent access point for per-student statistics
/// so that views never import [DatabaseHelper] directly for these queries.
///
/// Data flow:
///   View → StudentRepository → DatabaseHelper (SQLite)
class StudentRepository {
  final DatabaseHelper _db;

  StudentRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  // ── User / Profile ─────────────────────────────────────────────────────────

  /// Returns the user record for [uid], or `null` if not found locally.
  Future<AppUser?> getUser(String uid) => _db.getUser(uid);

  /// Returns all users whose role equals [role] (case-insensitive).
  Future<List<AppUser>> getUsersByRole(String role) =>
      _db.getUsersByRole(role);

  // ── Meals ──────────────────────────────────────────────────────────────────

  /// Returns all approved meals belonging to [userId].
  Future<List<Meal>> getMeals(String userId) => _db.getMeals(userId);

  /// Returns the timestamp of the most recent meal logged by [userId],
  /// or `null` if the student has never logged one.
  Future<DateTime?> getLatestMealTimestamp(String userId) =>
      _db.getLatestMealTimestamp(userId);

  /// Returns meals logged by [userId] whose timestamp falls within
  /// [[startDate], [endDate]].
  Future<List<Map<String, dynamic>>> getUserMealsInRange(
    String userId,
    DateTime startDate,
    DateTime endDate,
  ) =>
      _db.getUserMealsInRange(userId, startDate, endDate);

  // ── Activity ───────────────────────────────────────────────────────────────

  /// Returns activity records for [userId] within the given date range.
  Future<List<Map<String, dynamic>>> getUserActivitiesInRange(
    String userId,
    DateTime startDate,
    DateTime endDate,
  ) =>
      _db.getUserActivitiesInRange(userId, startDate, endDate);

  // ── Learning / Articles ────────────────────────────────────────────────────

  /// Returns article-read records for [userId].
  Future<List<Map<String, dynamic>>> getUserArticleReads(String userId) =>
      _db.getUserArticleReads(userId);

  /// Returns the total number of distinct articles read by [userId].
  Future<int> getUserTotalArticlesRead(String userId) =>
      _db.getUserTotalArticlesRead(userId);

  // ── Quiz / Points ──────────────────────────────────────────────────────────

  /// Returns the average quiz score (0–100) for [userId].
  Future<double> getUserAverageScore(String userId) =>
      _db.getUserAverageScore(userId);

  /// Returns the cumulative wellness points for [userId].
  Future<int> getUserTotalPoints(String userId) =>
      _db.getUserTotalPoints(userId);
}
