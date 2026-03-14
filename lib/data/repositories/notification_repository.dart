import '../datasources/sqlite/database_helper.dart';
import '../models/user.dart';

/// Repository for in-app notification data.
///
/// Covers two domains:
///  1. Teacher → Student posts (quotes, reminders).
///  2. Inactivity alerts used by the teacher-facing notification list.
///
/// Data flow:
///   View → NotificationRepository → DatabaseHelper (SQLite)
class NotificationRepository {
  final DatabaseHelper _db;

  NotificationRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  // ── Teacher Posts ──────────────────────────────────────────────────────────

  /// Fetches teacher posts visible to a student.
  ///
  /// Pass [type] to filter by post type (e.g. `'quote'`, `'reminder'`,
  /// `'question'`). Omit [type] to retrieve all types.
  Future<List<Map<String, dynamic>>> getTeacherPostsForStudent({
    required String userId,
    String? section,
    String? type,
  }) =>
      _db.getTeacherPostsForStudent(
        userId: userId,
        section: section,
        type: type,
      );

  /// Persists a new teacher post (quote / reminder / question).
  Future<void> saveTeacherPost({
    required String teacherName,
    required String type,
    required String targetType,
    String? targetValue,
    required String message,
  }) =>
      _db.saveTeacherPost(
        teacherName: teacherName,
        type: type,
        targetType: targetType,
        targetValue: targetValue,
        message: message,
      );

  /// Records that [userId] has seen the posts identified by [postIds].
  Future<void> markTeacherPostsAsSeen(
    String userId,
    List<int> postIds,
  ) =>
      _db.markTeacherPostsAsSeen(userId, postIds);

  /// Returns the set of post IDs already seen by [userId].
  Future<Set<int>> getSeenTeacherPostIds(String userId) =>
      _db.getSeenTeacherPostIds(userId);

  // ── Student / Inactivity ───────────────────────────────────────────────────

  /// Looks up a single user by [uid].
  Future<AppUser?> getUser(String uid) => _db.getUser(uid);

  /// Returns all users whose [role] matches (case-insensitive).
  Future<List<AppUser>> getUsersByRole(String role) =>
      _db.getUsersByRole(role);

  /// Returns the most recent meal timestamp for [userId], or `null` if the
  /// student has never logged a meal.
  Future<DateTime?> getLatestMealTimestamp(String userId) =>
      _db.getLatestMealTimestamp(userId);

  /// Returns the average quiz score (0-100) for [userId].
  Future<double> getUserAverageScore(String userId) =>
      _db.getUserAverageScore(userId);
}
