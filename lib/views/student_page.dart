import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/bottom_nav_controller.dart';
import '../controllers/points_controller.dart';
import '../controllers/auth_controller.dart';
import '../database/database_helper.dart';
import '../models/nav_item.dart';
import 'student_meal_review_page.dart';
import 'widgets/top_app_bar.dart';
import 'base_scaffold.dart';

class StudentPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const StudentPage({super.key, this.bottomNavController});

  @override
  State<StudentPage> createState() => _StudentPageState();
}

class _StudentPageState extends State<StudentPage> {
  late PointsController _pointsController;
  late final BottomNavController _localBottomNavController;
  bool _isHandlingNavTap = false;
  String? _currentUserId;
  String _currentUserName = 'Student';
  String _currentUserGrade = '-';
  String _currentUserSection = '-';
  int _notificationCount = 0;
  List<Map<String, dynamic>> _tips = [];
  List<Map<String, dynamic>> _reminders = [];
  final DatabaseHelper _dbHelper = DatabaseHelper();
  bool _isLoadingMeals = true;
  Timer? _postRefreshTimer;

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
      initialIndex: 0,
    );
    _localBottomNavController.index.addListener(_handleLocalNavTap);
    _initializePoints();
    _postRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _loadMeals();
    });
  }

  @override
  void dispose() {
    _postRefreshTimer?.cancel();
    _localBottomNavController.index.removeListener(_handleLocalNavTap);
    _localBottomNavController.dispose();
    super.dispose();
  }

  Future<void> _handleLocalNavTap() async {
    if (!mounted || _isHandlingNavTap) return;
    final controller = widget.bottomNavController;
    if (controller != null) return;

    final index = _localBottomNavController.index.value;
    final route = _localBottomNavController.items[index].route;
    if (route.isEmpty || route == '/student') return;

    _isHandlingNavTap = true;
    try {
      await Navigator.of(context).pushNamed(route);
      if (!mounted) return;
      _localBottomNavController.setIndex(0);
      await _loadMeals();
    } finally {
      _isHandlingNavTap = false;
    }
  }

  Future<void> _openMealReviewPage() async {
    if (_currentUserId == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudentMealReviewPage(userId: _currentUserId!),
      ),
    );
    if (!mounted) return;
    await _loadMeals();
  }

  Future<void> _initializePoints() async {
    final authController = Provider.of<AuthController>(context, listen: false);
    final user = await authController.currentUser;
    final dbUser = user == null ? null : await _dbHelper.getUser(user.uid);
    final displayName = ((dbUser?.name ?? user?.name) ?? '').trim();
    if (!mounted) return;

    setState(() {
      _currentUserId = user?.uid;
      _currentUserName = displayName.isNotEmpty ? displayName : 'Student';
      _currentUserGrade =
          ((dbUser?.grade ?? user?.grade) ?? '').trim().isNotEmpty
          ? (dbUser?.grade ?? user?.grade)!.trim()
          : '-';
      _currentUserSection =
          ((dbUser?.section ?? user?.section) ?? '').trim().isNotEmpty
          ? (dbUser?.section ?? user?.section)!.trim()
          : '-';
    });

    if (_currentUserId != null) {
      if (mounted) {
        _pointsController = Provider.of<PointsController>(
          context,
          listen: false,
        );
        await _pointsController.initializePoints(_currentUserId!);
        await _pointsController.deductInactivityPoints(_currentUserId!);
        await _pointsController.awardDailyActivity(_currentUserId!);
        await _loadMeals();
      }
    }
  }

  Future<void> _loadMeals() async {
    if (_currentUserId == null) return;
    final authController = Provider.of<AuthController>(context, listen: false);

    setState(() => _isLoadingMeals = true);
    try {
      final currentUser = await authController.currentUser;
      final dbUser = currentUser == null
          ? null
          : await _dbHelper.getUser(currentUser.uid);
      final effectiveSection = ((dbUser?.section ?? currentUser?.section) ?? '')
          .trim();
      final posts = await _dbHelper.getTeacherPostsForStudent(
        userId: _currentUserId!,
        section: effectiveSection.isEmpty ? null : effectiveSection,
      );
      final teacherPosts = await _dbHelper.getTeacherPostsForStudent(
        userId: _currentUserId!,
        section: effectiveSection.isEmpty ? null : effectiveSection,
      );
      final tips = teacherPosts.where((post) {
        final type = (post['type'] as String?)?.toLowerCase();
        return type == 'quote';
      }).toList();
      final reminders = teacherPosts.where((post) {
        final type = (post['type'] as String?)?.toLowerCase();
        return type == 'reminder';
      }).toList();
      final seenIds = await _dbHelper.getSeenTeacherPostIds(_currentUserId!);
      final notifCount = posts.where((post) {
        final type = (post['type'] as String?)?.toLowerCase();
        final id = post['id'] as int?;
        final isNotification = type == 'quote' || type == 'reminder';
        final isSeen = id != null && seenIds.contains(id);
        return isNotification && !isSeen;
      }).length;

      setState(() {
        _notificationCount = notifCount;
        _tips = tips;
        _reminders = reminders;
        _isLoadingMeals = false;
      });
    } catch (e) {
      setState(() => _isLoadingMeals = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading meals: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveController =
        widget.bottomNavController ?? _localBottomNavController;

    final appBar = AppTopBar(
      title: 'NutriTrack HS',
      controller: effectiveController,
      showBack: false,
      notificationCount: _notificationCount,
      onNotification: () async {
        await Navigator.of(context).pushNamed('/notifications');
        if (!mounted) return;
        await _loadMeals();
      },
    );
    return PopScope(
      canPop: false,
      child: BaseScaffold(
        controller: effectiveController,
        appBar: appBar,
        body: _buildStudentContent(context),
        showBottomNav: true,
      ),
    );
  }

  Widget _buildStudentContent(BuildContext context) {
    return Consumer<PointsController>(
      builder: (context, pointsController, child) {
        const brown = Color(0xFF7B3A10);
        const brownDark = Color(0xFF5C2A08);
        const green = Color(0xFF2E8B57);
        const bg = Color(0xFFF9F6F2);

        final wellnessScore = pointsController.totalPoints;
        final ringProgress = wellnessScore <= 0
            ? 0.0
            : (wellnessScore / (wellnessScore + 10)).clamp(0.0, 1.0);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hi, $_currentUserName! 👋',
                      style: const TextStyle(
                        fontFamily: 'Pacifico',
                        fontSize: 32,
                        color: brownDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Grade $_currentUserGrade • Section $_currentUserSection',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7A675A),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Color.fromRGBO(0, 0, 0, 0.07),
                            blurRadius: 12,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          const Text(
                            '✨ Your Wellness Score',
                            style: TextStyle(
                              fontFamily: 'Pacifico',
                              fontSize: 22,
                              color: brownDark,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 150,
                                height: 150,
                                child: CircularProgressIndicator(
                                  value: ringProgress,
                                  strokeWidth: 10,
                                  backgroundColor: const Color(0xFFE8E0D8),
                                  color: brown,
                                ),
                              ),
                              Column(
                                children: [
                                  Text(
                                    '$wellnessScore',
                                    style: const TextStyle(
                                      fontSize: 42,
                                      fontWeight: FontWeight.w700,
                                      color: brownDark,
                                      height: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.favorite,
                                        color: green,
                                        size: 14,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Wellness Score',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: green,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Keep up the great work! 🌟',
                            style: TextStyle(fontSize: 15, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: brown,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'The Surprising Ways\nYou Can Stay Healthy',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontFamily: 'Pacifico',
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Track your meals, learn about healthy eating, and take quizzes to test your knowledge.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Color.fromRGBO(255, 255, 255, 0.65),
                          width: 1.4,
                        ),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      onPressed: () async {
                        if (!mounted) return;
                        Navigator.of(context).pushNamed('/learn');
                      },
                      child: const Text('Explore the Risks →'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                'Daily Tasks & Reminders',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: brownDark,
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _buildTaskCard(
                      emoji: '🧠',
                      title: 'Complete Quiz',
                      achieved: false,
                      background: const Color(0xFFFFF0A0),
                      onTap: () async {
                        if (!mounted) return;
                        Navigator.of(context).pushNamed('/quiz');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTaskCard(
                      emoji: '🍽️',
                      title: 'Log Meal',
                      achieved: true,
                      background: const Color(0xFFC8F5E8),
                      onTap: () async {
                        if (!mounted) return;
                        Navigator.of(context).pushNamed('/log_meal');
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _DashboardDot(active: false),
                  SizedBox(width: 6),
                  _DashboardDot(active: true),
                ],
              ),

              const SizedBox(height: 18),

              const Text(
                'Quick Links',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: brownDark,
                ),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _buildQuickLinkCard(
                      icon: Icons.restaurant,
                      title: 'Log Meal',
                      color: green,
                      onTap: () async {
                        if (!mounted) return;
                        Navigator.of(context).pushNamed('/log_meal');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildQuickLinkCard(
                      icon: Icons.menu_book,
                      title: 'Learn Hub',
                      subtitle: 'Trusted sources and online links',
                      color: const Color(0xFF2C3E7A),
                      onTap: () async {
                        if (!mounted) return;
                        Navigator.of(context).pushNamed('/learn');
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _buildQuickLinkCard(
                      icon: Icons.extension,
                      title: 'Take Quiz',
                      color: const Color(0xFF8B2252),
                      onTap: () async {
                        if (!mounted) return;
                        Navigator.of(context).pushNamed('/quiz');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildQuickLinkCard(
                      icon: Icons.show_chart,
                      title: 'View Progress',
                      color: const Color(0xFF2C5F7A),
                      onTap: () async {
                        if (!mounted) return;
                        Navigator.of(context).pushNamed('/progress');
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              _buildQuickLinkCard(
                icon: Icons.person,
                title: 'Profile',
                color: const Color(0xFF5C4A28),
                onTap: () async {
                  if (!mounted) return;
                  Navigator.of(context).pushNamed('/student_profile');
                },
                fullWidth: true,
              ),

              const SizedBox(height: 12),

              _buildQuickLinkCard(
                icon: Icons.info,
                title: 'About App',
                color: const Color(0xFF3A3A3A),
                onTap: () async {
                  if (!mounted) return;
                  Navigator.of(context).pushNamed('/about');
                },
                fullWidth: true,
              ),

              const SizedBox(height: 24),

              // Meal History
              Row(
                children: [
                  const Text(
                    'Log Meal Review',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: _openMealReviewPage,
                    child: const Text('Open'),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              if (_isLoadingMeals)
                const Center(child: CircularProgressIndicator())
              else
                InkWell(
                  onTap: _openMealReviewPage,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.receipt_long,
                          color: Colors.deepOrange,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Tap to view full meal history and review status',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 24),

              // Recent Activity
              const SizedBox(height: 16),

              FutureBuilder<List<Map<String, dynamic>>>(
                future: _currentUserId != null
                    ? pointsController.getWeeklyActivity(_currentUserId!)
                    : Future.value([]),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final activities = snapshot.data ?? [];
                  if (activities.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.history, color: Colors.grey),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'No recent activity. Start earning points by logging meals, reading articles, or taking quizzes!',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return Column(
                    children: activities.take(5).map((activity) {
                      final activityType = activity['activity_type'] as String;
                      final points = activity['points'] as int;
                      final timestamp = DateTime.parse(
                        activity['timestamp'] as String,
                      );

                      String activityText;
                      IconData activityIcon;

                      switch (activityType) {
                        case 'daily_login':
                          activityText = 'Daily login bonus';
                          activityIcon = Icons.login;
                          break;
                        case 'meal_logged':
                          activityText = 'Meal logged';
                          activityIcon = Icons.restaurant;
                          break;
                        case 'article_read':
                          activityText = 'Article read';
                          activityIcon = Icons.menu_book;
                          break;
                        case 'quiz_started':
                          activityText = 'Quiz started';
                          activityIcon = Icons.quiz;
                          break;
                        case 'progress_viewed':
                          activityText = 'Progress viewed';
                          activityIcon = Icons.trending_up;
                          break;
                        case 'inactivity_penalty':
                          activityText = 'Inactivity penalty';
                          activityIcon = Icons.warning;
                          break;
                        default:
                          activityText = activityType;
                          activityIcon = Icons.star;
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              activityIcon,
                              size: 20,
                              color: points > 0 ? Colors.green : Colors.red,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                activityText,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                            Text(
                              '${points > 0 ? '+' : ''}$points pts',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: points > 0 ? Colors.green : Colors.red,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),

              const SizedBox(height: 24),

              // Separate teacher tips and reminders.
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.format_quote, color: Colors.green),
                        SizedBox(width: 10),
                        Text(
                          'Tips',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A6B33),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_tips.isEmpty)
                      const Text(
                        'No tips from your teacher yet.',
                        style: TextStyle(fontSize: 14),
                      )
                    else
                      ..._tips.take(2).map((item) {
                        return _teacherPostCard(item, 'Quote');
                      }),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Icon(Icons.notifications_active, color: Colors.green),
                        SizedBox(width: 10),
                        Text(
                          'Reminders',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A6B33),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (_reminders.isEmpty)
                      const Text(
                        'No reminders from your teacher yet.',
                        style: TextStyle(fontSize: 14),
                      )
                    else
                      ..._reminders.take(2).map((item) {
                        return _teacherPostCard(item, 'Reminder');
                      }),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTaskCard({
    required String emoji,
    required String title,
    required bool achieved,
    required Color background,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.06),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 70,
              height: 70,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 30)),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: achieved
                    ? const Color(0xFFD4EDDA)
                    : const Color(0xFFFFF3CD),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                achieved ? 'Achieved ✓' : 'Pending',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: achieved
                      ? const Color(0xFF1A6B33)
                      : const Color(0xFF92660A),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _teacherPostCard(Map<String, dynamic> item, String badgeText) {
    final message = (item['message'] as String?) ?? '';
    final createdAt = DateTime.tryParse((item['created_at'] as String?) ?? '');
    final dateLabel = createdAt == null
        ? ''
        : '${createdAt.month}/${createdAt.day}/${createdAt.year}';

    final isQuote = badgeText == 'Quote';
    final badgeBg = isQuote ? const Color(0xFFFFE9D7) : const Color(0xFFDFF5E4);
    final badgeColor = isQuote
        ? const Color(0xFF8B3A10)
        : const Color(0xFF1A6B33);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE1EBDD)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(message, style: const TextStyle(fontSize: 14)),
          if (dateLabel.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              dateLabel,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6E7A6A)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickLinkCard({
    required IconData icon,
    required String title,
    required Color color,
    String? subtitle,
    required VoidCallback onTap,
    bool fullWidth = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: fullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.06),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: Color(0xFF6A6A6A)),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DashboardDot extends StatelessWidget {
  const _DashboardDot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: active ? 24 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: active ? const Color(0xFF7B3A10) : const Color(0xFFDDDDDD),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}
