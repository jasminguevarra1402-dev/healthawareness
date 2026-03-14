import 'package:flutter/material.dart';
import '../../data/datasources/sqlite/database_helper.dart';

class PointsController extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  int _totalPoints = 0;
  bool _wasActiveToday = false;

  int get totalPoints => _totalPoints;
  bool get wasActiveToday => _wasActiveToday;

  // Initialize points for a user
  Future<void> initializePoints(String userId) async {
    _totalPoints = await _dbHelper.getUserTotalPoints(userId);
    _wasActiveToday = await _dbHelper.wasUserActiveToday(userId);
    notifyListeners();
  }

  // Award points for daily activity
  Future<void> awardDailyActivity(String userId) async {
    if (!_wasActiveToday) {
      await _dbHelper.insertUserActivity(userId, 'daily_login', 1);
      _totalPoints += 1;
      _wasActiveToday = true;
      notifyListeners();
    }
  }

  // Award points for completing activities
  Future<void> awardActivityPoints(
    String userId,
    String activityType,
    int points,
  ) async {
    await _dbHelper.insertUserActivity(userId, activityType, points);
    _totalPoints += points;
    notifyListeners();
  }

  // Deduct 1 point for every calendar day the student did not log in.
  // Walks backwards from yesterday and stamps each missed day with an
  // 'inactivity_penalty' record dated on that actual day, so the history
  // stays accurate and double-penalisation is impossible.
  Future<void> deductInactivityPoints(String userId) async {
    // Never penalise days before the account's very first login.
    final firstLoginDate = await _dbHelper.getFirstActivityDate(
      userId,
      'daily_login',
    );
    if (firstLoginDate == null) return; // No login ever yet – skip.

    // Normalise to a comparable YYYY-MM-DD string.
    final firstLoginDateStr =
        '${firstLoginDate.year.toString().padLeft(4, '0')}-'
        '${firstLoginDate.month.toString().padLeft(2, '0')}-'
        '${firstLoginDate.day.toString().padLeft(2, '0')}';

    final today = DateTime.now();
    int deductions = 0;

    // Walk backwards one day at a time (up to one year).
    for (int i = 1; i <= 365; i++) {
      final day = today.subtract(Duration(days: i));
      final dayStr = day.toIso8601String().split('T')[0];

      // Stop before account creation — nothing to penalise.
      if (dayStr.compareTo(firstLoginDateStr) < 0) break;

      // Already penalised for this day → fully caught up, stop.
      final alreadyPenalized = await _dbHelper.hasUserActivityTypeOnDate(
        userId,
        'inactivity_penalty',
        dayStr,
      );
      if (alreadyPenalized) break;

      // Student logged in on this day → no penalty needed, stop here.
      final hadLogin = await _dbHelper.hasUserActivityTypeOnDate(
        userId,
        'daily_login',
        dayStr,
      );
      if (hadLogin) break;

      // Missed day — record penalty stamped on that day's date.
      await _dbHelper.insertUserActivityOnDate(
        userId,
        'inactivity_penalty',
        -1,
        dayStr,
      );
      deductions++;
    }

    if (deductions > 0) {
      _totalPoints -= deductions;
      notifyListeners();
    }
  }

  // Get activity history for the last 7 days
  Future<List<Map<String, dynamic>>> getWeeklyActivity(String userId) async {
    final endDate = DateTime.now();
    final startDate = endDate.subtract(const Duration(days: 7));
    return await _dbHelper.getUserActivitiesInRange(userId, startDate, endDate);
  }

  // Get streak of consecutive active days
  Future<int> getActivityStreak(String userId) async {
    final activities = await getWeeklyActivity(userId);
    final dates = activities.map((a) => a['date'] as String).toSet().toList()
      ..sort((a, b) => b.compareTo(a)); // Sort descending

    int streak = 0;
    DateTime currentDate = DateTime.now();

    for (String date in dates) {
      final activityDate = DateTime.parse(date);
      final daysDiff = currentDate.difference(activityDate).inDays;

      if (daysDiff == streak) {
        streak++;
      } else {
        break;
      }
    }

    return streak;
  }

  // Clear all points (for testing or reset)
  Future<void> clearPoints(String userId) async {
    await _dbHelper.clearUserActivities(userId);
    _totalPoints = 0;
    _wasActiveToday = false;
    notifyListeners();
  }
}
