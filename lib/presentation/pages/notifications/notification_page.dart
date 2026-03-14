import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/repositories/meal_approval_repository.dart';
import '../../../data/models/nav_item.dart';
import '../../../data/models/pending_approval.dart';
import '../../../data/models/user.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';

class NotificationPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const NotificationPage({super.key, this.bottomNavController});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  final NotificationRepository _notifRepo = NotificationRepository();
  final MealApprovalRepository _approvalRepo = MealApprovalRepository();
  late final BottomNavController _localBottomNavController;
  bool _isHandlingNavTap = false;
  bool _isLoading = true;
  String _role = 'Student';
  String _studentName = 'Student';

  List<PendingApproval> _pendingApprovals = [];
  List<AppUser> _students = [];
  List<Map<String, dynamic>> _teacherPosts = [];
  final Set<int> _dismissedTeacherPostIds = <int>{};
  final Set<int> _readApprovalIds = <int>{};
  final Set<int> _dismissedApprovalIds = <int>{};
  List<_InactivityAlert> _inactivityAlerts = [];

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
    _loadData();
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
    if (route.isEmpty) return;

    _isHandlingNavTap = true;
    try {
      if (route == '/student') {
        Navigator.of(context).pushReplacementNamed('/student');
      } else {
        Navigator.of(context).pushReplacementNamed(route);
      }
    } finally {
      _isHandlingNavTap = false;
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final auth = Provider.of<AuthController>(context, listen: false);
    final user = await auth.currentUser;

    if (user == null) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      return;
    }

    final role = user.role.toLowerCase();
    if (role == 'teacher' || role == 'admin' || role == 'canteen') {
      final approvals = await _approvalRepo.getPendingApprovals();
      final students = await _notifRepo.getUsersByRole('Student');
      final inactivityAlerts = <_InactivityAlert>[];
      final now = DateTime.now();
      for (final student in students) {
        final latestMeal = await _notifRepo.getLatestMealTimestamp(student.uid);
        final daysWithoutMeal = latestMeal == null
            ? 999
            : now
                  .difference(
                    DateTime(latestMeal.year, latestMeal.month, latestMeal.day),
                  )
                  .inDays;
        if (daysWithoutMeal >= 1) {
          inactivityAlerts.add(
            _InactivityAlert(
              student: student,
              daysWithoutMeal: daysWithoutMeal,
            ),
          );
        }
      }
      inactivityAlerts.sort(
        (a, b) => b.daysWithoutMeal.compareTo(a.daysWithoutMeal),
      );

      if (!mounted) return;
      setState(() {
        _role = user.role;
        _pendingApprovals = approvals;
        _students = students;
        _inactivityAlerts = inactivityAlerts.take(5).toList();
        _teacherPosts = [];
        _isLoading = false;
      });
      return;
    }

    final dbUser = await _notifRepo.getUser(user.uid);
    final effectiveSection = ((dbUser?.section ?? user.section) ?? '').trim();
    final posts = await _notifRepo.getTeacherPostsForStudent(
      userId: user.uid,
      section: effectiveSection.isEmpty ? null : effectiveSection,
    );
    final filteredPosts = posts.where((post) {
      final type = (post['type'] as String?)?.toLowerCase();
      return type == 'quote' || type == 'reminder';
    }).toList();

    final postIds = filteredPosts
        .map((post) => post['id'])
        .whereType<int>()
        .toList();
    await _notifRepo.markTeacherPostsAsSeen(user.uid, postIds);

    if (!mounted) return;
    setState(() {
      _role = user.role;
      _studentName = ((dbUser?.name ?? user.name)).trim().isNotEmpty
          ? (dbUser?.name ?? user.name).trim()
          : 'Student';
      _teacherPosts = filteredPosts;
      _pendingApprovals = [];
      _isLoading = false;
    });
  }

  Future<void> _approve(int id) async {
    await _approvalRepo.approveMeal(id);
    await _loadData();
  }

  Future<void> _reject(int id) async {
    await _approvalRepo.rejectMeal(id);
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final isStudentRole =
        _role.toLowerCase() != 'teacher' &&
        _role.toLowerCase() != 'admin' &&
        _role.toLowerCase() != 'canteen';

    if (isStudentRole) {
      final effectiveController =
          widget.bottomNavController ?? _localBottomNavController;
      return BaseScaffold(
        controller: effectiveController,
        showBottomNav: false,
        body: _buildStudentNotificationBody(),
      );
    }

    final appBar = AppTopBar(
      title: 'Notification',
      showBack: true,
      showNotification: false,
      controller: widget.bottomNavController,
      onBack: () => Navigator.of(context).pop(),
    );

    final body = _isLoading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _loadData,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children:
                  _role.toLowerCase() == 'teacher' ||
                      _role.toLowerCase() == 'admin' ||
                      _role.toLowerCase() == 'canteen'
                  ? _buildTeacherNotifications()
                  : _buildStudentNotifications(),
            ),
          );

    if (widget.bottomNavController != null) {
      return BaseScaffold(
        controller: widget.bottomNavController!,
        appBar: appBar,
        body: body,
        showBottomNav: false,
      );
    }

    return Scaffold(appBar: appBar, body: body);
  }

  Widget _buildStudentNotificationBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final visibleTeacherPosts = _teacherPosts.where((post) {
      final id = post['id'] as int?;
      if (id == null) return true;
      return !_dismissedTeacherPostIds.contains(id);
    }).toList();

    return Column(
      children: [
        _buildStudentHeader(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadData,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
              children: [
                ...visibleTeacherPosts.map(_buildTeacherStyledCard),
                if (visibleTeacherPosts.isEmpty) _buildEmptyCard(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                Navigator.of(context).pushReplacementNamed('/student');
              }
            },
            icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          ),
          const Expanded(
            child: Center(
              child: Text(
                'Notification',
                style: TextStyle(
                  fontFamily: 'Pacifico',
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF2D2416),
                ),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildTeacherStyledCard(Map<String, dynamic> post) {
    final type = ((post['type'] as String?) ?? 'quote').toLowerCase();
    final message = (post['message'] as String?) ?? '';
    final postId = post['id'] as int?;
    final isQuote = type == 'quote';
    final isReminder = type == 'reminder';

    final headerColor = isReminder
        ? const Color(0xFFEFFFF0)
        : const Color(0xFFFFF0EE);
    final iconBg = isReminder
        ? const Color(0xFFE8FDE8)
        : const Color(0xFFFDE8E8);
    final iconEmoji = isReminder ? '🥗' : '✦';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8E8E8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 6,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: headerColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'From: Teacher',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF555555),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: postId == null
                      ? null
                      : () {
                          setState(() {
                            _dismissedTeacherPostIds.add(postId);
                          });
                        },
                  icon: const Icon(
                    Icons.close,
                    size: 18,
                    color: Color(0xFF888888),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 22),
            child: Column(
              children: [
                if (isQuote) ...[
                  const CircleAvatar(
                    radius: 36,
                    backgroundColor: Color(0xFFDDDDDD),
                    child: Text('👩‍🏫', style: TextStyle(fontSize: 28)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Hi, $_studentName!',
                    style: const TextStyle(
                      fontFamily: 'Pacifico',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 30,
                    ),
                    height: 2,
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                      gradient: LinearGradient(
                        colors: [Color(0xFFFF6B6B), Color(0xFFFF8E8E)],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(iconEmoji, style: const TextStyle(fontSize: 22)),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontStyle: isQuote ? FontStyle.italic : FontStyle.normal,
                    color: const Color(0xFF1A1A1A),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isReminder
                      ? "Small improvements add up to big results. You're doing great!"
                      : 'Keep up the great work! Every healthy choice you make powers your journey to a happier, healthier you.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: Color(0xFF777777),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8E8E8)),
      ),
      child: const Text(
        'No notifications yet.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: Color(0xFF777777)),
      ),
    );
  }

  List<Widget> _buildTeacherNotifications() {
    final visibleApprovals = _pendingApprovals.where((approval) {
      final id = approval.id;
      if (id == null) return true;
      if (_dismissedApprovalIds.contains(id)) return false;
      return true;
    }).toList();

    final unreadCount = _pendingApprovals.where((approval) {
      final id = approval.id;
      if (id == null) return false;
      return !_dismissedApprovalIds.contains(id) &&
          !_readApprovalIds.contains(id);
    }).length;

    final now = DateTime.now();
    var pendingToday = 0;
    var pendingYesterday = 0;
    for (final approval in _pendingApprovals) {
      final daysAgo = now
          .difference(
            DateTime(
              approval.submittedAt.year,
              approval.submittedAt.month,
              approval.submittedAt.day,
            ),
          )
          .inDays;
      if (daysAgo == 0) pendingToday++;
      if (daysAgo == 1) pendingYesterday++;
    }

    return [
      ...visibleApprovals.take(4).map(_buildTeacherApprovalCard),
      _buildSummaryCard(unreadCount, pendingToday, pendingYesterday),
      ..._inactivityAlerts.map(_buildInactivityCard),
    ];
  }

  Widget _buildTeacherApprovalCard(PendingApproval approval) {
    final id = approval.id;
    final isHealthy = approval.healthClassification.toLowerCase() == 'healthy';
    final name = _studentNameByUid(approval.userId);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 4,
            decoration: const BoxDecoration(
              color: Color(0xFF5B6FD4),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'New Food Verification Request',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _relativeTime(approval.submittedAt),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF888888),
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: id == null
                          ? null
                          : () {
                              setState(() {
                                _readApprovalIds.add(id);
                                _dismissedApprovalIds.add(id);
                              });
                            },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 2),
                        child: Text(
                          '×',
                          style: TextStyle(
                            fontSize: 18,
                            color: Color(0xFF888888),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF1A1A1A),
                      height: 1.5,
                    ),
                    children: [
                      TextSpan(text: '$name submitted '),
                      TextSpan(
                        text: '"${approval.foodName}"',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: ' for ${approval.mealType.toLowerCase()}.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text(
                      'Classification: ',
                      style: TextStyle(fontSize: 13, color: Color(0xFF888888)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isHealthy
                            ? const Color(0xFFE6F7EE)
                            : const Color(0xFFFDECEA),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isHealthy ? '✓ Healthy' : approval.healthClassification,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isHealthy
                              ? const Color(0xFF2E9E60)
                              : const Color(0xFFD93025),
                        ),
                      ),
                    ),
                  ],
                ),
                if (approval.photoPath != null &&
                    approval.photoPath!.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.image_outlined,
                          size: 14,
                          color: Color(0xFF888888),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Photo Attached',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF888888),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: id == null
                            ? null
                            : () {
                                setState(() {
                                  _readApprovalIds.add(id);
                                });
                                Navigator.of(
                                  context,
                                ).pushNamed('/meal_approvals');
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5B6FD4),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Review Now'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: id == null
                            ? null
                            : () {
                                setState(() {
                                  _readApprovalIds.add(id);
                                });
                              },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1A1A1A),
                          side: const BorderSide(
                            color: Color(0xFFD0CAC3),
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('View Later'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: id == null ? null : () => _approve(id),
                        icon: const Icon(
                          Icons.check_circle,
                          color: Colors.green,
                        ),
                        label: const Text('Approve'),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: id == null ? null : () => _reject(id),
                        icon: const Icon(Icons.cancel, color: Colors.red),
                        label: const Text('Reject'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(
    int unreadCount,
    int todayCount,
    int yesterdayCount,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 4,
            decoration: const BoxDecoration(
              color: Color(0xFFE87722),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Daily Verification Summary',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  '3:00 PM',
                  style: TextStyle(fontSize: 12, color: Color(0xFF888888)),
                ),
                const SizedBox(height: 10),
                Text(
                  'You have $unreadCount pending food verifications waiting for review.',
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 8),
                Text(
                  '• $todayCount from today\n• $yesterdayCount from yesterday',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF888888),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/meal_approvals'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE87722),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Review all'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInactivityCard(_InactivityAlert alert) {
    return FutureBuilder<double>(
      future: _notifRepo.getUserAverageScore(alert.student.uid),
      builder: (context, snapshot) {
        final score = (snapshot.data ?? 45).round();
        final daysWithout = alert.daysWithoutMeal;
        final dayText = daysWithout >= 999
            ? 'has not logged any meals yet'
            : 'has not logged meals in $daysWithout day${daysWithout == 1 ? '' : 's'}';
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 4,
                decoration: const BoxDecoration(
                  color: Color(0xFFD93025),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Student Alert',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '5 mins ago',
                      style: TextStyle(fontSize: 12, color: Color(0xFF888888)),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${alert.student.name} $dayText and has low activity.',
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Current wellness score: $score',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF5B6FD4),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Message prompt opened for ${alert.student.name}.',
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD93025),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text('Send Message'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/progress'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1A1A1A),
                              side: const BorderSide(
                                color: Color(0xFFD0CAC3),
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text('View Details'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _studentNameByUid(String uid) {
    for (final student in _students) {
      if (student.uid == uid) return student.name;
    }
    return uid;
  }

  String _relativeTime(DateTime submittedAt) {
    final now = DateTime.now();
    final diff = now.difference(submittedAt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mins ago';
    if (diff.inHours < 24) return '${diff.inHours} hrs ago';
    return '${diff.inDays} day${diff.inDays == 1 ? '' : 's'} ago';
  }

  List<Widget> _buildStudentNotifications() {
    if (_teacherPosts.isEmpty) {
      return const [
        Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('No notifications yet.'),
          ),
        ),
      ];
    }

    return _teacherPosts
        .map(
          (post) => Card(
            child: ListTile(
              leading: Icon(_iconForType((post['type'] as String?) ?? 'quote')),
              title: Text((post['message'] as String?) ?? ''),
              subtitle: Text(
                'From ${(post['teacher_name'] as String?) ?? 'Teacher'} • ${_labelForType((post['type'] as String?) ?? 'quote')}',
              ),
            ),
          ),
        )
        .toList();
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'reminder':
        return Icons.alarm;
      case 'question':
        return Icons.quiz;
      case 'quote':
      default:
        return Icons.format_quote;
    }
  }

  String _labelForType(String type) {
    switch (type) {
      case 'reminder':
        return 'Reminder';
      case 'question':
        return 'Reflection Question';
      case 'quote':
      default:
        return 'Quote';
    }
  }
}

class _InactivityAlert {
  final AppUser student;
  final int daysWithoutMeal;

  const _InactivityAlert({
    required this.student,
    required this.daysWithoutMeal,
  });
}
