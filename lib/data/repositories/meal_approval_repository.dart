import '../datasources/sqlite/database_helper.dart';
import '../models/pending_approval.dart';
import '../models/user.dart';

/// Repository for meal-approval workflow.
///
/// Abstracts all [DatabaseHelper] calls related to pending approvals so that
/// views never import [DatabaseHelper] directly for this domain.
///
/// Data flow:
///   View → MealApprovalRepository → DatabaseHelper (SQLite)
class MealApprovalRepository {
  final DatabaseHelper _db;

  MealApprovalRepository({DatabaseHelper? db})
      : _db = db ?? DatabaseHelper();

  // ── Queries ────────────────────────────────────────────────────────────────

  /// Returns every pending meal-approval record (all students).
  Future<List<PendingApproval>> getPendingApprovals() =>
      _db.getPendingApprovals();

  /// Looks up a user by [uid] so callers can resolve names from UIDs.
  Future<AppUser?> getUser(String uid) => _db.getUser(uid);

  // ── Commands ───────────────────────────────────────────────────────────────

  /// Submits a new meal entry into the pending-approval queue.
  Future<void> submitMealForApproval(
    String userId,
    String foodName,
    String mealType,
    int calories,
    String healthClassification,
    String? photoPath,
  ) =>
      _db.submitMealForApproval(
        userId,
        foodName,
        mealType,
        calories,
        healthClassification,
        photoPath,
      );

  /// Marks the approval record [id] as approved and copies it to the
  /// meals table.
  Future<void> approveMeal(int id) => _db.approveMeal(id);

  /// Marks the approval record [id] as rejected.
  Future<void> rejectMeal(int id) => _db.rejectMeal(id);
}
