import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/auth_controller.dart';
import '../controllers/bottom_nav_controller.dart';
import '../controllers/points_controller.dart';
import '../database/database_helper.dart';
import '../models/nav_item.dart';
import '../models/user.dart';
import 'base_scaffold.dart';
import 'widgets/top_app_bar.dart';

class StudentProfilePage extends StatefulWidget {
  const StudentProfilePage({super.key});

  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  late final BottomNavController _localBottomNavController;
  bool _isHandlingNavTap = false;

  bool _loading = true;
  int _selectedTab = 0;

  AppUser? _student;
  double _quizPerformance = 0;
  double _mealQuality = 0;
  double _learningProgress = 0;
  int _healthyMeals = 0;
  int _unhealthyMeals = 0;

  List<Map<String, dynamic>> _recentActivities = [];
  List<Map<String, dynamic>> _recentMeals = [];
  List<Map<String, dynamic>> _recentReads = [];

  AppUser _effectiveProfileUser(AppUser primary, AppUser? secondary) {
    final primaryName = primary.name.trim();
    final secondaryName = (secondary?.name ?? '').trim();
    final primaryEmail = primary.email.trim();
    final secondaryEmail = (secondary?.email ?? '').trim();
    final primaryGrade = (primary.grade ?? '').trim();
    final secondaryGrade = (secondary?.grade ?? '').trim();
    final primarySection = (primary.section ?? '').trim();
    final secondarySection = (secondary?.section ?? '').trim();

    return AppUser(
      uid: primary.uid,
      name: primaryName.isNotEmpty ? primaryName : secondaryName,
      email: primaryEmail.isNotEmpty ? primaryEmail : secondaryEmail,
      role: primary.role,
      grade: primaryGrade.isNotEmpty
          ? primaryGrade
          : (secondaryGrade.isNotEmpty ? secondaryGrade : null),
      section: primarySection.isNotEmpty
          ? primarySection
          : (secondarySection.isNotEmpty ? secondarySection : null),
    );
  }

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
      initialIndex: 1,
    );
    _localBottomNavController.index.addListener(_handleLocalNavTap);
    _loadProfile();
  }

  @override
  void dispose() {
    _localBottomNavController.index.removeListener(_handleLocalNavTap);
    _localBottomNavController.dispose();
    super.dispose();
  }

  Future<void> _handleLocalNavTap() async {
    if (!mounted || _isHandlingNavTap) {
      return;
    }

    final index = _localBottomNavController.index.value;
    final route = _localBottomNavController.items[index].route;
    if (route.isEmpty) {
      return;
    }

    _isHandlingNavTap = true;
    try {
      Navigator.of(context).pushReplacementNamed(route);
    } finally {
      _isHandlingNavTap = false;
    }
  }

  Future<void> _loadProfile() async {
    final auth = Provider.of<AuthController>(context, listen: false);
    final pointsController = Provider.of<PointsController>(
      context,
      listen: false,
    );
    final user = await auth.currentUser;

    if (user == null) {
      if (!mounted) return;
      setState(() => _loading = false);
      return;
    }

    final dbUser = await _dbHelper.getUser(user.uid);
    final profileUser = _effectiveProfileUser(user, dbUser);

    await pointsController.initializePoints(profileUser.uid);

    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    final quizScores = await _dbHelper.getUserQuizScoresInRange(
      profileUser.uid,
      weekAgo,
      now,
    );
    final meals = await _dbHelper.getUserMealsInRange(
      profileUser.uid,
      DateTime(2000),
      now,
    );
    final activity = await _dbHelper.getUserActivitiesInRange(
      profileUser.uid,
      weekAgo,
      now,
    );
    final reads = await _dbHelper.getUserArticleReads(profileUser.uid);

    final weeklyReads = reads.where((item) {
      final ts = item['timestamp'] as String?;
      final parsed = ts == null ? null : DateTime.tryParse(ts);
      if (parsed == null) return false;
      return parsed.isAfter(weekAgo);
    }).toList();

    final quizAvg = quizScores.isEmpty
        ? 0.0
        : quizScores
                  .map((e) => (e['percentage'] as num?)?.toDouble() ?? 0)
                  .reduce((a, b) => a + b) /
              quizScores.length;

    final healthyMeals = meals.where((meal) {
      final calories = (meal['calories'] as num?)?.toInt() ?? 0;
      return calories > 0 && calories <= 500;
    }).length;
    final unhealthyMeals = meals.where((meal) {
      final calories = (meal['calories'] as num?)?.toInt() ?? 0;
      return calories > 500;
    }).length;

    final totalClassifiedMeals = healthyMeals + unhealthyMeals;
    final mealQuality = totalClassifiedMeals == 0
        ? 0.0
        : ((healthyMeals / totalClassifiedMeals) * 100)
              .clamp(0, 100)
              .toDouble();
    final learning = (weeklyReads.length * 20).clamp(0, 100).toDouble();

    if (!mounted) return;
    setState(() {
      _student = profileUser;
      _quizPerformance = quizAvg;
      _mealQuality = mealQuality;
      _healthyMeals = healthyMeals;
      _unhealthyMeals = unhealthyMeals;
      _learningProgress = learning;
      _recentActivities = activity.take(5).toList();
      _recentMeals = meals;
      _recentReads = reads.take(10).toList();
      _loading = false;
    });
  }

  String _activityLabel(String type) {
    switch (type) {
      case 'daily_login':
        return 'Daily login';
      case 'meal_logged':
        return 'Logged meal';
      case 'article_read':
        return 'Read article';
      case 'quiz_started':
        return 'Completed quiz';
      case 'progress_viewed':
        return 'Viewed progress';
      case 'inactivity_penalty':
        return 'Inactivity penalty';
      default:
        return type;
    }
  }

  String _formatDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return 'No date';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return '${dt.month}/${dt.day}/${dt.year} • ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final pointsController = context.watch<PointsController>();
    final profileName = _student?.name.trim().isNotEmpty == true
        ? _student!.name
        : 'Student';
    final profileGrade = _student?.grade?.trim().isNotEmpty == true
        ? _student!.grade!
        : '-';
    final profileSection = _student?.section?.trim().isNotEmpty == true
        ? _student!.section!
        : '-';
    final appBar = AppTopBar(
      title: 'Profile',
      controller: _localBottomNavController,
      showNotification: false,
      onBack: () => Navigator.of(context).maybePop(),
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert, color: Colors.black87),
        onSelected: (value) async {
          if (value == 'logout') {
            final auth = Provider.of<AuthController>(context, listen: false);
            await auth.logout(context);
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            enabled: false,
            value: 'profile_info',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profileName,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D2416),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Grade $profileGrade • Section $profileSection',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF7A675A),
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(),
          const PopupMenuItem<String>(
            value: 'logout',
            child: Row(
              children: [
                Icon(Icons.logout, size: 18, color: Color(0xFFD63B3B)),
                SizedBox(width: 8),
                Text('Log out'),
              ],
            ),
          ),
        ],
      ),
    );

    return BaseScaffold(
      controller: _localBottomNavController,
      appBar: appBar,
      showBottomNav: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProfileCard(pointsController.totalPoints),
                  const SizedBox(height: 16),
                  _buildTabs(),
                  const SizedBox(height: 20),
                  if (_selectedTab == 0) _buildOverview(),
                  if (_selectedTab == 1) _buildMealLogs(),
                  if (_selectedTab == 2) _buildLearning(),
                ],
              ),
            ),
    );
  }

  Widget _buildProfileCard(int points) {
    final name = _student?.name.trim().isNotEmpty == true
        ? _student!.name
        : 'Student';
    final grade = _student?.grade?.trim().isNotEmpty == true
        ? _student!.grade!
        : '-';
    final section = _student?.section?.trim().isNotEmpty == true
        ? _student!.section!
        : '-';
    final wellnessScore = points;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEAF6E2), Color(0xFFDDF0D0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(72, 130, 48, 0.13),
            blurRadius: 18,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFC8DBA8), Color(0xFFA8C880)],
                  ),
                ),
                child: const Text('🧑', style: TextStyle(fontSize: 30)),
              ),
              Positioned(
                right: 1,
                bottom: 1,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: const Color(0xFF43A047),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E2E12),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Grade $grade | Section: $section',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF4A6030),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Wellness Score: $wellnessScore',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF2E7D32),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 20),
            color: const Color(0xFF4A6030),
            tooltip: 'Edit Profile',
            onPressed: () => _showEditProfileDialog(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    final labels = ['Overview', 'Meal Logs', 'Learning'];
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFEBE6DD),
        borderRadius: BorderRadius.circular(50),
      ),
      padding: const EdgeInsets.all(5),
      child: Row(
        children: List.generate(labels.length, (index) {
          final active = _selectedTab == index;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(50),
              onTap: () => setState(() => _selectedTab = index),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? const Color(0xFF5C4A28) : Colors.transparent,
                  borderRadius: BorderRadius.circular(50),
                  boxShadow: active
                      ? const [
                          BoxShadow(
                            color: Color.fromRGBO(92, 74, 40, 0.32),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  labels[index],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : const Color(0xFF8A7A68),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildOverview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "This Week's Performance",
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF2D2416),
          ),
        ),
        const SizedBox(height: 14),
        _perfRow(
          icon: '✓',
          iconBg: const Color(0xFFE6F4EA),
          label: 'Quiz Performance',
          percent: _quizPerformance,
          fillGradient: const LinearGradient(
            colors: [Color(0xFF66BB6A), Color(0xFF2E7D32)],
          ),
        ),
        _perfRow(
          icon: '🍽',
          iconBg: const Color(0xFFFFF3E0),
          label: 'Meal Quality',
          percent: _mealQuality,
          fillGradient: const LinearGradient(
            colors: [Color(0xFFFFA726), Color(0xFFE65100)],
          ),
          detail: 'Healthy: $_healthyMeals • Unhealthy: $_unhealthyMeals',
        ),
        _perfRow(
          icon: '📄',
          iconBg: const Color(0xFFFCE8E6),
          label: 'Articles Read',
          percent: _learningProgress,
          fillGradient: const LinearGradient(
            colors: [Color(0xFFEF5350), Color(0xFF7F0000)],
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Recent Activity',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF2D2416),
          ),
        ),
        const SizedBox(height: 12),
        if (_recentActivities.isEmpty)
          _emptyCard('No recent activity yet.')
        else
          ..._recentActivities.map((activity) {
            final type = (activity['activity_type'] as String?) ?? 'Activity';
            final ts = activity['timestamp'] as String?;
            return _activityCard(_activityLabel(type), _formatDateTime(ts));
          }),
      ],
    );
  }

  Widget _buildMealLogs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'All Meal Logs',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF2D2416),
          ),
        ),
        const SizedBox(height: 12),
        if (_recentMeals.isEmpty)
          _emptyCard('No meal logs yet.')
        else
          ..._recentMeals.map((meal) {
            final name = (meal['name'] as String?) ?? 'Meal';
            final timestamp = (meal['timestamp'] as String?) ?? '';
            final mealType = (meal['type'] as String?) ?? '';
            final calories = (meal['calories'] as num?)?.toInt() ?? 0;
            final quality = calories > 500 ? 'Unhealthy' : 'Healthy';
            return _activityCard(
              '$name ($mealType) • $quality',
              _formatDateTime(timestamp),
            );
          }),
      ],
    );
  }

  Widget _buildLearning() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Learning Activity',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF2D2416),
          ),
        ),
        const SizedBox(height: 12),
        if (_recentReads.isEmpty)
          _emptyCard('No article reads yet.')
        else
          ..._recentReads.map((read) {
            final articleId = (read['articleId'] as String?) ?? 'Article';
            final timestamp = (read['timestamp'] as String?) ?? '';
            return _activityCard(
              'Read article: $articleId',
              _formatDateTime(timestamp),
            );
          }),
      ],
    );
  }

  Widget _perfRow({
    required String icon,
    required Color iconBg,
    required String label,
    required double percent,
    required Gradient fillGradient,
    String? detail,
  }) {
    final clamped = percent.clamp(0, 100).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Text(icon, style: const TextStyle(fontSize: 11)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D2416),
                  ),
                ),
              ),
              Text(
                '${clamped.toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2D2416),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: clamped / 100,
              minHeight: 10,
              backgroundColor: const Color(0xFFE4DDD4),
              valueColor: AlwaysStoppedAnimation<Color>(
                (fillGradient as LinearGradient).colors.last,
              ),
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                detail,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF7A675A),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static const List<String> _gradeOptions = ['7', '8', '9', '10'];
  static const List<String> _sectionOptions = ['A', 'B', 'C', 'D'];

  Future<void> _showEditProfileDialog() async {
    if (_student == null) return;

    final auth = Provider.of<AuthController>(context, listen: false);
    final nameCtl = TextEditingController(text: _student!.name);
    String selectedGrade = _gradeOptions.contains(_student!.grade)
        ? _student!.grade!
        : _gradeOptions.first;
    String selectedSection = _sectionOptions.contains(_student!.section)
        ? _student!.section!
        : _sectionOptions.first;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlg) => AlertDialog(
          title: const Text('Edit Profile'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedGrade,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Grade'),
                  items: _gradeOptions
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedGrade = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedSection,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Section'),
                  items: _sectionOptions
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedSection = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final updatedName = nameCtl.text.trim();
                if (updatedName.isEmpty) return;

                final updated = AppUser(
                  uid: _student!.uid,
                  name: updatedName,
                  email: _student!.email,
                  role: _student!.role,
                  grade: selectedGrade,
                  section: selectedSection,
                );

                await auth.updateStudentProfile(updated);

                if (!mounted || !dlgCtx.mounted) return;
                Navigator.of(dlgCtx).pop();
                await _loadProfile();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Profile updated.')),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    nameCtl.dispose();
  }

  Widget _activityCard(String title, String time) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: const Border(
          left: BorderSide(color: Color(0xFF8D6E3F), width: 3),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.055),
            blurRadius: 8,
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
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Color(0xFF2D2416),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            time,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFFA09080),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: const TextStyle(color: Color(0xFF8A7A68))),
    );
  }
}
