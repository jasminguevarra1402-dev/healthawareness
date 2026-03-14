import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../../data/datasources/sqlite/database_helper.dart';
import '../../../data/repositories/student_repository.dart';
import '../../../data/models/nav_item.dart';
import '../../../data/models/user.dart';
import '../../../core/widgets/base_scaffold.dart';
import '../../../core/widgets/app_top_bar.dart';

class ProgressPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const ProgressPage({super.key, this.bottomNavController});

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final StudentRepository _studentRepo = StudentRepository();
  late final BottomNavController _localBottomNavController;

  bool _isHandlingNavTap = false;
  bool _isLoading = true;

  AppUser? _currentUser;
  int _currentStreak = 0;
  int _longestStreak = 0;
  List<Map<String, dynamic>> _todayMeals = [];
  List<Map<String, dynamic>> _quizScores = [];

  _AnalyticsRange _analyticsRange = _AnalyticsRange.week;
  List<String> _analyticsLabels = [];
  List<int> _healthyMealCounts = [];
  List<int> _unhealthyMealCounts = [];
  List<double> _quizAverages = [];
  int _completedTasksInRange = 0;
  double _excellentPercent = 0;
  double _goodPercent = 0;
  double _needsSupportPercent = 0;
  bool _isExportingPdf = false;

  static const int _streakGoalDays = 10;

  @override
  void initState() {
    super.initState();
    _localBottomNavController = BottomNavController(
      items: const [
        NavItem(title: 'Home', icon: Icons.home, route: '/student'),
        NavItem(title: 'Log Meal', icon: Icons.restaurant, route: '/log_meal'),
        NavItem(title: 'Learn', icon: Icons.menu_book, route: '/learn'),
        NavItem(title: 'Quiz', icon: Icons.quiz, route: '/quiz'),
        NavItem(title: 'Progress', icon: Icons.trending_up, route: '/progress'),
      ],
      initialIndex: 4,
    );
    _localBottomNavController.index.addListener(_handleLocalNavTap);
    _loadProgress();
  }

  @override
  void dispose() {
    _localBottomNavController.index.removeListener(_handleLocalNavTap);
    _localBottomNavController.dispose();
    super.dispose();
  }

  Future<void> _handleLocalNavTap() async {
    if (!mounted || _isHandlingNavTap || widget.bottomNavController != null) {
      return;
    }

    final index = _localBottomNavController.index.value;
    final route = _localBottomNavController.items[index].route;
    if (route.isEmpty || route == '/progress') {
      return;
    }

    _isHandlingNavTap = true;
    try {
      Navigator.of(context).pushReplacementNamed(route);
    } finally {
      _isHandlingNavTap = false;
    }
  }

  Future<void> _loadProgress() async {
    final authController = Provider.of<AuthController>(context, listen: false);
    final user = await authController.currentUser;

    if (!mounted) {
      return;
    }

    if (user == null) {
      setState(() {
        _currentUser = user;
        _isLoading = false;
      });
      return;
    }

    if (user.role == 'Teacher' ||
        user.role == 'Admin' ||
        user.role == 'Canteen') {
      await _loadTeacherAnalytics(user);
      return;
    }

    if (user.role != 'Student') {
      setState(() {
        _currentUser = user;
        _isLoading = false;
      });
      return;
    }

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final activeDates = await _getActiveDates(user.uid);
    final todayMeals = await _studentRepo.getUserMealsInRange(
      user.uid,
      todayStart,
      todayEnd,
    );
    final quizScores = await _dbHelper.getUserQuizScores(user.uid);

    if (!mounted) {
      return;
    }

    setState(() {
      _currentUser = user;
      _todayMeals = todayMeals;
      _quizScores = quizScores;
      _currentStreak = _calculateCurrentStreak(activeDates);
      _longestStreak = _calculateLongestStreak(activeDates);
      _isLoading = false;
    });
  }

  Future<void> _loadTeacherAnalytics(AppUser user) async {
    final range = _analyticsDateRange(_analyticsRange);

    final meals = await _dbHelper.getAllMealsInRange(range.start, range.end);
    final quizzes = await _dbHelper.getAllQuizScoresInRange(
      range.start,
      range.end,
    );
    final completedTasks = await _dbHelper.getCompletedApprovalsCountInRange(
      range.start,
      range.end,
    );
    final students = await _studentRepo.getUsersByRole('Student');

    final labels = _buildRangeLabels(_analyticsRange, range.start, range.end);
    final healthy = List<int>.filled(labels.length, 0);
    final unhealthy = List<int>.filled(labels.length, 0);
    final quizBuckets = List<List<double>>.generate(
      labels.length,
      (_) => <double>[],
    );

    for (final meal in meals) {
      final rawTs = meal['timestamp'] as String?;
      final ts = rawTs == null ? null : DateTime.tryParse(rawTs);
      if (ts == null) {
        continue;
      }
      final bucket = _bucketIndex(
        _analyticsRange,
        ts,
        range.start,
        labels.length,
      );
      if (bucket < 0 || bucket >= labels.length) {
        continue;
      }
      final calories = (meal['calories'] as num?)?.toInt() ?? 0;
      if (calories <= 500) {
        healthy[bucket] += 1;
      } else {
        unhealthy[bucket] += 1;
      }
    }

    for (final quiz in quizzes) {
      final rawTs = quiz['timestamp'] as String?;
      final ts = rawTs == null ? null : DateTime.tryParse(rawTs);
      if (ts == null) {
        continue;
      }
      final bucket = _bucketIndex(
        _analyticsRange,
        ts,
        range.start,
        labels.length,
      );
      if (bucket < 0 || bucket >= labels.length) {
        continue;
      }
      final percentage = (quiz['percentage'] as num?)?.toDouble() ?? 0;
      quizBuckets[bucket].add(percentage);
    }

    final quizAverages = quizBuckets.map((bucket) {
      if (bucket.isEmpty) {
        return 0.0;
      }
      final sum = bucket.fold<double>(0, (acc, item) => acc + item);
      return sum / bucket.length;
    }).toList();

    var excellent = 0;
    var good = 0;
    var needsSupport = 0;

    for (final student in students) {
      final studentQuizzes = await _dbHelper.getUserQuizScoresInRange(
        student.uid,
        range.start,
        range.end,
      );
      final studentMeals = await _studentRepo.getUserMealsInRange(
        student.uid,
        range.start,
        range.end,
      );

      final quizAvg = studentQuizzes.isEmpty
          ? 0.0
          : studentQuizzes
                    .map(
                      (score) => (score['percentage'] as num?)?.toDouble() ?? 0,
                    )
                    .reduce((a, b) => a + b) /
                studentQuizzes.length;
      final mealScore = (studentMeals.length * 10).clamp(0, 100).toDouble();
      final wellness = (quizAvg * 0.7) + (mealScore * 0.3);

      if (wellness >= 85) {
        excellent += 1;
      } else if (wellness >= 60) {
        good += 1;
      } else {
        needsSupport += 1;
      }
    }

    final totalStudents = students.isEmpty ? 1 : students.length;

    if (!mounted) {
      return;
    }

    setState(() {
      _currentUser = user;
      _analyticsLabels = labels;
      _healthyMealCounts = healthy;
      _unhealthyMealCounts = unhealthy;
      _quizAverages = quizAverages;
      _completedTasksInRange = completedTasks;
      _excellentPercent = (excellent / totalStudents) * 100;
      _goodPercent = (good / totalStudents) * 100;
      _needsSupportPercent = (needsSupport / totalStudents) * 100;
      _isLoading = false;
    });
  }

  Future<Set<DateTime>> _getActiveDates(String userId) async {
    final activities = await _dbHelper.getUserActivities(userId);
    final quizScores = await _dbHelper.getUserQuizScores(userId);
    final meals = await _studentRepo.getMeals(userId);

    final dates = <DateTime>{};

    for (final activity in activities) {
      final dateString = activity['date'] as String?;
      if (dateString == null || dateString.isEmpty) {
        continue;
      }
      final parsed = DateTime.tryParse(dateString);
      if (parsed != null) {
        dates.add(DateTime(parsed.year, parsed.month, parsed.day));
      }
    }

    for (final score in quizScores) {
      final timestampString = score['timestamp'] as String?;
      if (timestampString == null || timestampString.isEmpty) {
        continue;
      }
      final parsed = DateTime.tryParse(timestampString);
      if (parsed != null) {
        dates.add(DateTime(parsed.year, parsed.month, parsed.day));
      }
    }

    for (final meal in meals) {
      final parsed = DateTime.tryParse(meal.timestamp.toIso8601String());
      if (parsed != null) {
        dates.add(DateTime(parsed.year, parsed.month, parsed.day));
      }
    }

    return dates;
  }

  int _calculateCurrentStreak(Set<DateTime> activeDates) {
    if (activeDates.isEmpty) {
      return 0;
    }

    final today = DateTime.now();
    var cursor = DateTime(today.year, today.month, today.day);
    var streak = 0;

    while (activeDates.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return streak;
  }

  int _calculateLongestStreak(Set<DateTime> activeDates) {
    if (activeDates.isEmpty) {
      return 0;
    }

    final sorted = activeDates.toList()..sort((a, b) => a.compareTo(b));

    var longest = 1;
    var running = 1;

    for (var index = 1; index < sorted.length; index++) {
      final previous = sorted[index - 1];
      final current = sorted[index];
      final dayGap = current.difference(previous).inDays;

      if (dayGap == 1) {
        running++;
      } else if (dayGap > 1) {
        running = 1;
      }

      if (running > longest) {
        longest = running;
      }
    }

    return longest;
  }

  int _streakPercent(int streakDays) {
    final raw = (streakDays / _streakGoalDays) * 100;
    return raw.clamp(0, 100).round();
  }

  String _currentStreakDescription() {
    if (_currentStreak == 0) {
      return 'Log a meal or finish a quiz today to start your streak.';
    }
    if (_currentStreak >= _streakGoalDays) {
      return 'Excellent consistency! You reached your $_streakGoalDays-day goal.';
    }
    return "You're on a roll! Keep going for your $_streakGoalDays-day goal.";
  }

  String _longestStreakDescription() {
    if (_longestStreak == 0) {
      return 'No streak record yet. Your first active day starts it.';
    }
    return "Record breaker! Your best streak is $_longestStreak days.";
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) {
      return 'No date';
    }
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) {
      return iso;
    }
    return '${parsed.month}/${parsed.day}/${parsed.year}';
  }

  String _formatTime(String? iso) {
    if (iso == null || iso.isEmpty) {
      return '--:--';
    }
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) {
      return '--:--';
    }
    final hour = parsed.hour > 12
        ? parsed.hour - 12
        : (parsed.hour == 0 ? 12 : parsed.hour);
    final suffix = parsed.hour >= 12 ? 'PM' : 'AM';
    return '$hour:${parsed.minute.toString().padLeft(2, '0')} $suffix';
  }

  ({DateTime start, DateTime end}) _analyticsDateRange(_AnalyticsRange range) {
    final now = DateTime.now();
    switch (range) {
      case _AnalyticsRange.day:
        final start = DateTime(now.year, now.month, now.day);
        final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
        return (start: start, end: end);
      case _AnalyticsRange.week:
        final monday = now.subtract(Duration(days: now.weekday - 1));
        final start = DateTime(monday.year, monday.month, monday.day);
        final end = start.add(
          const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
        );
        return (start: start, end: end);
      case _AnalyticsRange.month:
        final start = DateTime(now.year, now.month, 1);
        final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
        return (start: start, end: end);
    }
  }

  List<String> _buildRangeLabels(
    _AnalyticsRange range,
    DateTime start,
    DateTime end,
  ) {
    switch (range) {
      case _AnalyticsRange.day:
        return ['Today'];
      case _AnalyticsRange.week:
        return ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      case _AnalyticsRange.month:
        return ['W1', 'W2', 'W3', 'W4'];
    }
  }

  int _bucketIndex(
    _AnalyticsRange range,
    DateTime timestamp,
    DateTime start,
    int bucketCount,
  ) {
    switch (range) {
      case _AnalyticsRange.day:
        return 0;
      case _AnalyticsRange.week:
        return timestamp.weekday - 1;
      case _AnalyticsRange.month:
        final index = ((timestamp.day - 1) / 7).floor();
        if (index >= bucketCount) {
          return bucketCount - 1;
        }
        return index;
    }
  }

  String _rangeLabel(_AnalyticsRange range) {
    switch (range) {
      case _AnalyticsRange.day:
        return 'Today';
      case _AnalyticsRange.week:
        return 'This Week';
      case _AnalyticsRange.month:
        return 'This Month';
    }
  }

  Future<void> _changeTeacherRange(_AnalyticsRange range) async {
    if (_analyticsRange == range || _currentUser == null) {
      return;
    }
    setState(() {
      _analyticsRange = range;
      _isLoading = true;
    });
    await _loadTeacherAnalytics(_currentUser!);
  }

  Widget _teacherDateFilter() {
    return PopupMenuButton<_AnalyticsRange>(
      onSelected: _changeTeacherRange,
      itemBuilder: (context) => const [
        PopupMenuItem(value: _AnalyticsRange.day, child: Text('Today')),
        PopupMenuItem(value: _AnalyticsRange.week, child: Text('This Week')),
        PopupMenuItem(value: _AnalyticsRange.month, child: Text('This Month')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE4DDD4), width: 1.5),
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            const Text('📅', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 10),
            Text(
              _rangeLabel(_analyticsRange),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF3D3028),
              ),
            ),
            const Spacer(),
            const Icon(Icons.chevron_right, color: Color(0xFFA09080)),
          ],
        ),
      ),
    );
  }

  Widget _teacherCard({
    required String title,
    String? subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2D2416),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFFA09080),
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
          ] else
            const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _teacherMealChart() {
    final maxValue = [
      ..._healthyMealCounts,
      ..._unhealthyMealCounts,
      1,
    ].reduce((a, b) => a > b ? a : b);

    return Column(
      children: [
        SizedBox(
          height: 170,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(_analyticsLabels.length, (index) {
              final healthy = _healthyMealCounts[index].toDouble();
              final unhealthy = _unhealthyMealCounts[index].toDouble();
              final healthyFactor = healthy / maxValue;
              final unhealthyFactor = unhealthy / maxValue;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 10,
                                height: 120 * healthyFactor,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF7B7FCC),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                width: 10,
                                height: 120 * unhealthyFactor,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8806A),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _analyticsLabels[index],
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF9E8E7E),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 10),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _LegendDot(color: Color(0xFF7B7FCC), label: 'Healthy'),
            SizedBox(width: 18),
            _LegendDot(color: Color(0xFFE8806A), label: 'Unhealthy'),
          ],
        ),
      ],
    );
  }

  Widget _teacherQuizTrend() {
    final maxValue = [
      _quizAverages.isEmpty ? 1 : _quizAverages.reduce((a, b) => a > b ? a : b),
      1,
    ].reduce((a, b) => a > b ? a : b);

    return Column(
      children: [
        ...List.generate(_analyticsLabels.length, (index) {
          final score = _quizAverages[index];
          final value = maxValue == 0
              ? 0.0
              : (score / maxValue).clamp(0.0, 1.0);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Text(
                    _analyticsLabels[index],
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF9E8E7E),
                    ),
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: value,
                      minHeight: 10,
                      backgroundColor: const Color(0xFFEDE8E0),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF8B8FD8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 42,
                  child: Text(
                    '${score.toStringAsFixed(0)}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF5A4A38),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _wellnessRow(String label, double percent, List<Color> colors) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D2416),
                  ),
                ),
              ),
              Text(
                '${percent.toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2D2416),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: const Color(0xFFEDE8E0),
              valueColor: AlwaysStoppedAnimation<Color>(colors.first),
            ),
          ),
        ],
      ),
    );
  }

  Widget _teacherAnalyticsContent() {
    return Container(
      color: const Color(0xFFF5F2F0),
      child: RefreshIndicator(
        onRefresh: () async {
          if (_currentUser != null) {
            await _loadTeacherAnalytics(_currentUser!);
          }
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(15, 16, 15, 16),
          children: [
            _teacherDateFilter(),
            const SizedBox(height: 16),
            _teacherCard(
              title: 'Completed Tasks (${_rangeLabel(_analyticsRange)})',
              subtitle:
                  'Approved meal verifications completed during the selected period.',
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '$_completedTasksInRange',
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2EAA6E),
                    height: 1,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _teacherCard(
              title: 'Weekly Meal Overview',
              subtitle:
                  'This chart displays the total meals logged by students throughout the selected period.',
              child: _teacherMealChart(),
            ),
            const SizedBox(height: 16),
            _teacherCard(
              title: 'Quiz Score Trend',
              subtitle:
                  'A trend view showing student quiz performance across recent assessments.',
              child: _teacherQuizTrend(),
            ),
            const SizedBox(height: 16),
            _teacherCard(
              title: 'Student Wellness Distribution',
              child: Column(
                children: [
                  _wellnessRow('Excellent', _excellentPercent, const [
                    Color(0xFF66BB6A),
                    Color(0xFF2E7D32),
                  ]),
                  _wellnessRow('Good', _goodPercent, const [
                    Color(0xFFFFA726),
                    Color(0xFFE65100),
                  ]),
                  _wellnessRow('Needs Support', _needsSupportPercent, const [
                    Color(0xFFEF5350),
                    Color(0xFF7F0000),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isExportingPdf ? null : _exportTeacherAnalyticsPdf,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8B3A10),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(50),
                  ),
                ),
                icon: _isExportingPdf
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.download),
                label: Text(
                  _isExportingPdf ? 'Exporting...' : 'Export PDF',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportTeacherAnalyticsPdf() async {
    if (_currentUser == null) {
      return;
    }

    setState(() => _isExportingPdf = true);

    try {
      final now = DateTime.now();
      final date =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final time =
          '${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
      final fileName = 'nutritrack_analytics_${date}_$time.pdf';

      final dbDir = await getDatabasesPath();
      final exportDir = Directory(p.join(dbDir, 'exports'));
      if (!await exportDir.exists()) {
        await exportDir.create(recursive: true);
      }

      final pdf = pw.Document();
      pdf.addPage(
        pw.MultiPage(
          build: (context) => [
            pw.Header(
              level: 0,
              child: pw.Text('NutriTrack HS Analytics Report'),
            ),
            pw.Paragraph(text: 'Generated: $date ${time.replaceAll('-', ':')}'),
            pw.Paragraph(text: 'Range: ${_rangeLabel(_analyticsRange)}'),
            pw.SizedBox(height: 8),
            pw.Text('Completed Tasks: $_completedTasksInRange'),
            pw.Text('Wellness Distribution:'),
            pw.Bullet(
              text: 'Excellent: ${_excellentPercent.toStringAsFixed(1)}%',
            ),
            pw.Bullet(text: 'Good: ${_goodPercent.toStringAsFixed(1)}%'),
            pw.Bullet(
              text:
                  'Needs Support: ${_needsSupportPercent.toStringAsFixed(1)}%',
            ),
            pw.SizedBox(height: 12),
            pw.Text('Meal Overview by Period:'),
            ...List.generate(_analyticsLabels.length, (index) {
              final label = _analyticsLabels[index];
              final healthy = index < _healthyMealCounts.length
                  ? _healthyMealCounts[index]
                  : 0;
              final unhealthy = index < _unhealthyMealCounts.length
                  ? _unhealthyMealCounts[index]
                  : 0;
              final quizAvg = index < _quizAverages.length
                  ? _quizAverages[index]
                  : 0;

              return pw.Bullet(
                text:
                    '$label | Healthy: $healthy | Unhealthy: $unhealthy | Quiz Avg: ${quizAvg.toStringAsFixed(1)}%',
              );
            }),
          ],
        ),
      );

      final filePath = p.join(exportDir.path, fileName);
      final file = File(filePath);
      await file.writeAsBytes(await pdf.save(), flush: true);

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF exported automatically to: $filePath')),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  Future<Map<int, List<Map<String, dynamic>>>> _loadAttemptAnswersByScore(
    List<int> scoreIds,
  ) async {
    final map = <int, List<Map<String, dynamic>>>{};
    for (final scoreId in scoreIds) {
      final answers = await _dbHelper.getQuizAttemptAnswers(scoreId);
      map[scoreId] = answers;
    }
    return map;
  }

  Widget _buildAttemptAnswers(List<Map<String, dynamic>> answers) {
    if (answers.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'Detailed answers are unavailable for this older attempt.',
          style: TextStyle(fontSize: 12, color: Color(0xFF8A7A68)),
        ),
      );
    }

    return Column(
      children: answers.map((answer) {
        final index = (answer['question_index'] as int?) ?? 0;
        final question = (answer['question_text'] as String?) ?? 'Question';
        final selected = (answer['selected_answer'] as String?) ?? 'No answer';
        final correct = (answer['correct_answer'] as String?) ?? '-';
        final isCorrect = ((answer['is_correct'] as int?) ?? 0) == 1;

        return Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isCorrect
                ? const Color(0xFFE8F8F0)
                : const Color(0xFFFFF4E6),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Q${index + 1}: $question',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2D2416),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your answer: $selected',
                style: TextStyle(
                  fontSize: 12,
                  color: isCorrect
                      ? const Color(0xFF2EAA6E)
                      : const Color(0xFFE8901A),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!isCorrect)
                Text(
                  'Correct answer: $correct',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF2EAA6E),
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  void _showQuizScoreDetail(Map<String, dynamic> selected) {
    final selectedId = selected['id'] as int?;
    if (selectedId == null) {
      return;
    }

    final previousAttempts = _quizScores
        .where((score) => score['id'] != selectedId)
        .take(5)
        .toList();
    final lookupIds = <int>[
      selectedId,
      ...previousAttempts.map((attempt) => attempt['id']).whereType<int>(),
    ];

    final selectedPercentage =
        (selected['percentage'] as num?)?.toDouble() ?? 0;
    final selectedScore = selected['score'] as int? ?? 0;
    final selectedTotal = selected['totalQuestions'] as int? ?? 0;

    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Quiz Attempt Details'),
          content: FutureBuilder<Map<int, List<Map<String, dynamic>>>>(
            future: _loadAttemptAnswersByScore(lookupIds),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final answersByScore = snapshot.data!;

              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Date: ${_formatDate(selected['timestamp'] as String?)}',
                    ),
                    Text(
                      'Time: ${_formatTime(selected['timestamp'] as String?)}',
                    ),
                    const SizedBox(height: 8),
                    Text('Score: $selectedScore/$selectedTotal'),
                    Text(
                      'Percentage: ${selectedPercentage.toStringAsFixed(1)}%',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Selected Attempt (Question-by-Question)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    _buildAttemptAnswers(
                      answersByScore[selectedId] ?? const [],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Previous Quizzes',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    if (previousAttempts.isEmpty)
                      const Text('No previous attempts yet.')
                    else
                      ...previousAttempts.map((attempt) {
                        final scoreId = attempt['id'] as int?;
                        final score = attempt['score'] as int? ?? 0;
                        final total = attempt['totalQuestions'] as int? ?? 0;
                        final percentage =
                            (attempt['percentage'] as num?)?.toDouble() ?? 0;
                        final details = scoreId == null
                            ? <Map<String, dynamic>>[]
                            : (answersByScore[scoreId] ?? const []);

                        return ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                            '${_formatDate(attempt['timestamp'] as String?)} - '
                            '$score/$total (${percentage.toStringAsFixed(1)}%)',
                            style: const TextStyle(fontSize: 13),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _buildAttemptAnswers(details),
                            ),
                          ],
                        );
                      }),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAccessState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock, size: 64, color: Colors.grey.shade500),
            const SizedBox(height: 12),
            const Text(
              'Student Progress Only',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'This page is available for student accounts.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStreakCard({
    required String label,
    required int value,
    required String description,
    required Color fillColor,
  }) {
    final percent = _streakPercent(value);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 13, 13, 11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFECE7DF)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFFA09080),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$value',
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2D2416),
                height: 1,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              description,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Color(0xFFA09080),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: percent / 100,
                      minHeight: 6,
                      backgroundColor: const Color(0xFFEDE8E0),
                      valueColor: AlwaysStoppedAnimation<Color>(fillColor),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$percent%',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFA09080),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgesCard() {
    final quizTopScore = _quizScores
        .map((score) => (score['percentage'] as num?)?.toDouble() ?? 0)
        .fold<double>(0, (highest, value) => value > highest ? value : highest);

    final badges = [
      _BadgeState(
        icon: '🍶',
        label: 'Water Warrior',
        unlocked: _todayMeals.isNotEmpty,
        unlockedColor: const Color(0xFFF5A623),
      ),
      _BadgeState(
        icon: '🍎',
        label: 'Nutrition Expert',
        unlocked: _todayMeals.length >= 3,
        unlockedColor: const Color(0xFF4A90D9),
      ),
      _BadgeState(
        icon: '⭐',
        label: '7-Days Streak',
        unlocked: _currentStreak >= 7,
        unlockedColor: const Color(0xFF4CAF50),
      ),
      _BadgeState(
        icon: '🧠',
        label: 'Quiz Expert',
        unlocked: quizTopScore >= 90,
        unlockedColor: const Color(0xFF6A8D3F),
      ),
      _BadgeState(
        icon: '🔥',
        label: '30-Days Streak',
        unlocked: _currentStreak >= 30,
        unlockedColor: const Color(0xFFAA6D39),
      ),
    ];

    final unlockedCount = badges.where((badge) => badge.unlocked).length;
    final lockedCount = badges.length - unlockedCount;
    final completePercent = ((unlockedCount / badges.length) * 100)
        .clamp(0, 100)
        .round();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Weekly Achievements & Badges',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2D2416),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: badges.map((badge) {
              final borderColor = badge.unlocked
                  ? badge.unlockedColor
                  : const Color(0xFFD0C8BE);
              final bgColor = badge.unlocked
                  ? badge.unlockedColor.withValues(alpha: 0.08)
                  : const Color(0xFFF8F6F3);
              final labelColor = badge.unlocked
                  ? const Color(0xFF2D2416)
                  : const Color(0xFFB0A090);

              return SizedBox(
                width: 94,
                child: Column(
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor, width: 2),
                      ),
                      child: Text(
                        badge.unlocked ? badge.icon : '🔒',
                        style: const TextStyle(fontSize: 28),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      badge.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: labelColor,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _badgeStat(
                unlockedCount.toString(),
                'Unlocked',
                const Color(0xFF4CAF50),
              ),
              _badgeStat(
                lockedCount.toString(),
                'Locked',
                const Color(0xFF9E8E7E),
              ),
              _badgeStat(
                '$completePercent%',
                'Complete',
                const Color(0xFF4A90D9),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badgeStat(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(
            top: const BorderSide(color: Color(0xFFF0EBE3)),
            left: label == 'Unlocked'
                ? BorderSide.none
                : const BorderSide(color: Color(0xFFF0EBE3)),
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFFA09080),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayMealLogs() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Today\'s Meal Logs',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2D2416),
            ),
          ),
          const SizedBox(height: 10),
          if (_todayMeals.isEmpty)
            const Text(
              'No meal logs today yet.',
              style: TextStyle(fontSize: 13, color: Color(0xFF9E8E7E)),
            )
          else
            ..._todayMeals.map((meal) {
              final timestamp = meal['timestamp'] as String?;
              final name = meal['name'] as String? ?? 'Meal';
              final type = meal['type'] as String? ?? 'Meal';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F4EE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$name • $type',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF2D2416),
                        ),
                      ),
                    ),
                    Text(
                      _formatTime(timestamp),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8A7A68),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildQuizScores() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quiz Scores',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2D2416),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tap any score to view that quiz attempt and previous quizzes.',
            style: TextStyle(fontSize: 12, color: Color(0xFF9E8E7E)),
          ),
          const SizedBox(height: 10),
          if (_quizScores.isEmpty)
            const Text(
              'No quiz scores yet.',
              style: TextStyle(fontSize: 13, color: Color(0xFF9E8E7E)),
            )
          else
            ..._quizScores.map((score) {
              final percentage = (score['percentage'] as num?)?.toDouble() ?? 0;
              final scoreValue = score['score'] as int? ?? 0;
              final total = score['totalQuestions'] as int? ?? 0;
              return InkWell(
                onTap: () => _showQuizScoreDetail(score),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F4EE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: percentage >= 70
                              ? const Color(0xFFE8F8F0)
                              : const Color(0xFFFFF4E6),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${percentage.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: percentage >= 70
                                ? const Color(0xFF2EAA6E)
                                : const Color(0xFFE8901A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Score: $scoreValue/$total',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF2D2416),
                          ),
                        ),
                      ),
                      Text(
                        _formatDate(score['timestamp'] as String?),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8A7A68),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final role = _currentUser?.role.toLowerCase();
    final isTeacherAnalytics =
        role == 'teacher' || role == 'admin' || role == 'canteen';

    if (isTeacherAnalytics) {
      return _teacherAnalyticsContent();
    }

    if (_currentUser == null || _currentUser?.role != 'Student') {
      return _buildAccessState();
    }

    return Container(
      color: const Color(0xFFF8F7F4),
      child: RefreshIndicator(
        onRefresh: _loadProgress,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
          children: [
            const Text(
              'Progress Streaks',
              style: TextStyle(
                fontFamily: 'Pacifico',
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2D2416),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _buildStreakCard(
                  label: 'Current Streak',
                  value: _currentStreak,
                  description: _currentStreakDescription(),
                  fillColor: const Color(0xFF4CAF50),
                ),
                const SizedBox(width: 10),
                _buildStreakCard(
                  label: 'Longest Streak',
                  value: _longestStreak,
                  description: _longestStreakDescription(),
                  fillColor: const Color(0xFF8B5E3C),
                ),
              ],
            ),
            _buildBadgesCard(),
            _buildTodayMealLogs(),
            _buildQuizScores(),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveController =
        widget.bottomNavController ?? _localBottomNavController;

    final role = _currentUser?.role.toLowerCase();
    final isTeacherAnalytics =
        role == 'teacher' || role == 'admin' || role == 'canteen';

    if (isTeacherAnalytics) {
      final appBar = AppTopBar(
        title: 'Analytics',
        showNotification: false,
        showBack: true,
        controller: widget.bottomNavController,
      );

      if (widget.bottomNavController != null) {
        return BaseScaffold(
          controller: widget.bottomNavController!,
          appBar: appBar,
          body: _content(context),
          showBottomNav: false,
        );
      }

      return Scaffold(appBar: appBar, body: _content(context));
    }

    final appBar = AppTopBar(
      title: 'Progress',
      controller: effectiveController,
      showNotification: false,
    );

    return BaseScaffold(
      controller: effectiveController,
      appBar: appBar,
      body: _content(context),
      showBottomNav: false,
    );
  }
}

class _BadgeState {
  final String icon;
  final String label;
  final bool unlocked;
  final Color unlockedColor;

  const _BadgeState({
    required this.icon,
    required this.label,
    required this.unlocked,
    required this.unlockedColor,
  });
}

enum _AnalyticsRange { day, week, month }

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5A4A38),
          ),
        ),
      ],
    );
  }
}
