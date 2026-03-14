import '../datasources/sqlite/database_helper.dart';
import '../models/user.dart';

/// Repository for quiz-related data access.
///
/// Wraps the [DatabaseHelper] calls used by the quiz feature so that
/// [QuizPage] has no direct dependency on the database layer.
///
/// Data flow:
///   QuizPage → QuizRepository → DatabaseHelper (SQLite)
class QuizRepository {
  final DatabaseHelper _db;

  QuizRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  // ── Queries ────────────────────────────────────────────────────────────────

  /// Looks up a user by [uid].  Used to resolve the student's section so the
  /// correct teacher-created quiz can be loaded.
  Future<AppUser?> getUser(String uid) => _db.getUser(uid);

  /// Fetches teacher posts of type `'question'` visible to the student
  /// identified by [userId] / [section].
  Future<List<Map<String, dynamic>>> getTeacherQuizForStudent({
    required String userId,
    String? section,
  }) =>
      _db.getTeacherPostsForStudent(
        userId: userId,
        section: section,
        type: 'question',
      );

  // ── Commands ───────────────────────────────────────────────────────────────

  /// Persists a completed quiz attempt:
  ///  - inserts a row in `quiz_scores`
  ///  - inserts one row per answer in `quiz_attempt_answers`
  Future<void> insertQuizScoreWithAnswers(
    String userId,
    int score,
    int totalQuestions,
    List<Map<String, dynamic>> attemptAnswers,
  ) =>
      _db.insertQuizScoreWithAnswers(
        userId,
        score,
        totalQuestions,
        attemptAnswers,
      );

  // ── Quiz completion lock ────────────────────────────────────────────────────

  /// Returns true if [userId] has already completed the quiz identified by
  /// [quizId].  Students are only allowed one attempt per quiz.
  Future<bool> hasCompletedQuiz(String userId, String quizId) =>
      _db.hasCompletedQuiz(userId, quizId);

  /// Returns the stored completion record (score / totalQuestions) or null
  /// if the student has not yet completed the quiz.
  Future<Map<String, dynamic>?> getQuizCompletion(
    String userId,
    String quizId,
  ) =>
      _db.getQuizCompletion(userId, quizId);

  /// Marks the quiz as completed for [userId].  Uses INSERT OR IGNORE so
  /// duplicate completions are silently discarded.
  Future<void> saveQuizCompletion(
    String userId,
    String quizId,
    int score,
    int totalQuestions,
  ) =>
      _db.saveQuizCompletion(userId, quizId, score, totalQuestions);
}
