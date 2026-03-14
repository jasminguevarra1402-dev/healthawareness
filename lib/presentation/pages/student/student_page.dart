import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../controllers/points_controller.dart';
import '../../controllers/auth_controller.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../../../data/models/nav_item.dart';
import './student_meal_review_page.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/dashboard_tile.dart';
import '../../../core/widgets/notification_tile.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../../core/widgets/stat_chip.dart';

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
  final NotificationRepository _notifRepo = NotificationRepository();
  final StudentRepository _studentRepo = StudentRepository();
  bool _isLoadingMeals = true;
  Timer? _postRefreshTimer;

  @override
  void initState() {
    super.initState();
    _localBottomNavController = BottomNavController(
      items: const [
        NavItem(
            title: 'Home',
            icon: Icons.home_outlined,
            activeIcon: Icons.home,
            route: '/student'),
        NavItem(
            title: 'Log Meal',
            icon: Icons.restaurant_outlined,
            activeIcon: Icons.restaurant,
            route: '/log_meal'),
        NavItem(
            title: 'Learn',
            icon: Icons.menu_book_outlined,
            activeIcon: Icons.menu_book,
            route: '/learn'),
        NavItem(
            title: 'Quiz',
            icon: Icons.quiz_outlined,
            activeIcon: Icons.quiz,
            route: '/quiz'),
        NavItem(
            title: 'Progress',
            icon: Icons.trending_up_outlined,
            activeIcon: Icons.trending_up,
            route: '/progress'),
        NavItem(
            title: 'Profile',
            icon: Icons.person_outline,
            activeIcon: Icons.person,
            route: '/student_profile'),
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
    final dbUser = user == null ? null : await _studentRepo.getUser(user.uid);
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
          : await _studentRepo.getUser(currentUser.uid);
      final effectiveSection = ((dbUser?.section ?? currentUser?.section) ?? '')
          .trim();
      final posts = await _notifRepo.getTeacherPostsForStudent(
        userId: _currentUserId!,
        section: effectiveSection.isEmpty ? null : effectiveSection,
      );
      final teacherPosts = await _notifRepo.getTeacherPostsForStudent(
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
      final seenIds = await _notifRepo.getSeenTeacherPostIds(_currentUserId!);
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
        final wellnessScore = pointsController.totalPoints;
        final ringProgress = wellnessScore <= 0
            ? 0.0
            : (wellnessScore / (wellnessScore + 10)).clamp(0.0, 1.0);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Greeting row ─────────────────────────────────────────────
              Row(
                children: [
                  ProfileAvatar(name: _currentUserName, radius: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hi, $_currentUserName! 👋',
                          style: const TextStyle(
                            fontFamily: 'Pacifico',
                            fontSize: 22,
                            color: AppColors.darkPrimary,
                          ),
                        ),
                        Text(
                          'Grade $_currentUserGrade • Section $_currentUserSection',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // ── Wellness score card ───────────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.softPurple,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      blurRadius: 10,
                      color: AppColors.cardShadow,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 80,
                          height: 80,
                          child: CircularProgressIndicator(
                            value: ringProgress,
                            strokeWidth: 8,
                            backgroundColor: Colors.white.withValues(alpha: 0.5),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.darkPrimary,
                            ),
                          ),
                        ),
                        Text(
                          '$wellnessScore',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Wellness Score',
                            style: TextStyle(
                              fontFamily: 'Pacifico',
                              fontSize: 18,
                              color: AppColors.darkPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Keep up the great work! 🌟',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: AppColors.darkPrimary,
                                width: 1.5,
                              ),
                              foregroundColor: AppColors.darkPrimary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/progress'),
                            child: const Text('View Progress'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ── Stats row ─────────────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: DashboardTile(
                      icon: Icons.restaurant_outlined,
                      title: 'Log Meal',
                      subtitle: 'Tap to log today',
                      backgroundColor: AppColors.softTeal,
                      onTap: () => Navigator.of(context).pushNamed('/log_meal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DashboardTile(
                      icon: Icons.quiz_outlined,
                      title: 'Take Quiz',
                      subtitle: 'Test your knowledge',
                      backgroundColor: AppColors.vanillaCream,
                      onTap: () => Navigator.of(context).pushNamed('/quiz'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // ── Learn & Progress row ──────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: DashboardTile(
                      icon: Icons.menu_book_outlined,
                      title: 'Learn Hub',
                      subtitle: 'Trusted articles',
                      backgroundColor: AppColors.vanillaCream,
                      onTap: () => Navigator.of(context).pushNamed('/learn'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DashboardTile(
                      icon: Icons.trending_up_outlined,
                      title: 'Progress',
                      subtitle: 'View your journey',
                      backgroundColor: AppColors.softTeal,
                      onTap: () =>
                          Navigator.of(context).pushNamed('/progress'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // ── Daily tasks header ────────────────────────────────────────
              const SectionHeader(title: 'Daily Tasks'),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _buildTaskCard(
                      emoji: '🧠',
                      title: 'Complete Quiz',
                      achieved: false,
                      background: AppColors.softPurple,
                      onTap: () => Navigator.of(context).pushNamed('/quiz'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTaskCard(
                      emoji: '🍽️',
                      title: 'Log Meal',
                      achieved: true,
                      background: AppColors.softTeal,
                      onTap: () =>
                          Navigator.of(context).pushNamed('/log_meal'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // ── Meal history ──────────────────────────────────────────────
              Row(
                children: [
                  const Expanded(
                    child: SectionHeader(title: 'Meal Review'),
                  ),
                  TextButton(
                    onPressed: _openMealReviewPage,
                    child: const Text(
                      'View All',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (_isLoadingMeals)
                const Center(child: CircularProgressIndicator())
              else
                GestureDetector(
                  onTap: _openMealReviewPage,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                      boxShadow: const [
                        BoxShadow(
                          blurRadius: 8,
                          color: AppColors.cardShadow,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.softTeal,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.receipt_long_outlined,
                            color: AppColors.darkPrimary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Tap to view meal history and review status',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 24),

              // ── Recent activity ───────────────────────────────────────────
              const SectionHeader(title: 'Recent Activity'),
              const SizedBox(height: 12),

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
                    return _emptyActivityCard();
                  }
                  return Column(
                    children: activities.take(5).map((activity) {
                      return _buildActivityItem(activity);
                    }).toList(),
                  );
                },
              ),

              const SizedBox(height: 24),

              // ── Teacher messages ──────────────────────────────────────────
              const SectionHeader(title: 'Teacher Messages'),
              const SizedBox(height: 12),

              if (_tips.isEmpty && _reminders.isEmpty)
                _emptyMessagesCard()
              else ...[
                if (_tips.isNotEmpty) ...[
                  const Text(
                    'Tips',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._tips.take(2).map(
                        (item) => _teacherPostCard(item, 'Quote'),
                      ),
                  const SizedBox(height: 12),
                ],
                if (_reminders.isNotEmpty) ...[
                  const Text(
                    'Reminders',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._reminders.take(2).map(
                        (item) => _teacherPostCard(item, 'Reminder'),
                      ),
                ],
              ],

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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              blurRadius: 8,
              color: AppColors.cardShadow,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 32)),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.darkPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                achieved ? 'Done ✓' : 'Pending',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: achieved ? AppColors.accent : AppColors.textSecondary,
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
        ? null
        : '${createdAt.month}/${createdAt.day}/${createdAt.year}';

    return NotificationTile(
      message: message,
      badge: badgeText,
      dateLabel: dateLabel,
    );
  }

  Widget _emptyActivityCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          Icon(Icons.history, color: AppColors.muted),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'No recent activity. Start earning points by logging meals, reading articles, or taking quizzes!',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyMessagesCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          Icon(Icons.chat_bubble_outline, color: AppColors.muted),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'No messages from your teacher yet.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityItem(Map<String, dynamic> activity) {
    final activityType = activity['activity_type'] as String;
    final points = activity['points'] as int;
    final timestamp = DateTime.parse(activity['timestamp'] as String);

    String activityText;
    IconData activityIcon;
    Color iconBg;

    switch (activityType) {
      case 'daily_login':
        activityText = 'Daily login bonus';
        activityIcon = Icons.login;
        iconBg = AppColors.softPurple;
        break;
      case 'meal_logged':
        activityText = 'Meal logged';
        activityIcon = Icons.restaurant;
        iconBg = AppColors.softTeal;
        break;
      case 'article_read':
        activityText = 'Article read';
        activityIcon = Icons.menu_book;
        iconBg = AppColors.vanillaCream;
        break;
      case 'quiz_started':
        activityText = 'Quiz started';
        activityIcon = Icons.quiz;
        iconBg = AppColors.softPurple;
        break;
      case 'progress_viewed':
        activityText = 'Progress viewed';
        activityIcon = Icons.trending_up;
        iconBg = AppColors.softTeal;
        break;
      case 'inactivity_penalty':
        activityText = 'Inactivity penalty';
        activityIcon = Icons.warning_amber_rounded;
        iconBg = AppColors.dangerLight;
        break;
      default:
        activityText = activityType;
        activityIcon = Icons.star_outline;
        iconBg = AppColors.softPurple;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(activityIcon, size: 18, color: AppColors.darkPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              activityText,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: AppColors.darkPrimary,
              ),
            ),
          ),
          Text(
            '${points > 0 ? '+' : ''}$points pts',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: points > 0 ? AppColors.accent : AppColors.danger,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
