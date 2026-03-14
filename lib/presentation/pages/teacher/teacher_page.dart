import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../../data/datasources/sqlite/database_helper.dart';
import '../../../data/repositories/meal_approval_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../../../data/models/nav_item.dart';
import '../../../data/models/pending_approval.dart';
import '../../../data/models/user.dart';
import '../notifications/notification_page.dart';
import './teacher_student_profile_page.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';
import '../../../core/constants/app_colors.dart';

class TeacherPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const TeacherPage({super.key, this.bottomNavController});

  @override
  State<TeacherPage> createState() => _TeacherPageState();
}

class _TeacherPageState extends State<TeacherPage> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final MealApprovalRepository _approvalRepo = MealApprovalRepository();
  final StudentRepository _studentRepo = StudentRepository();

  late final BottomNavController _localBottomNavController;
  bool _isHandlingNavTap = false;
  bool _isLoading = true;
  bool _showAllFood = false;
  bool _showAllPerf = false;

  String _teacherName = 'Teacher';
  String _teacherEmail = '';
  String _teacherRole = 'Teacher';
  int _notificationCount = 0;
  int _completedTasks = 0;
  int _pendingVerification = 0;

  List<PendingApproval> _pendingApprovals = [];
  Map<String, AppUser> _studentByUid = {};
  List<_StudentPerformance> _studentPerformance = [];
  List<_ClassSummary> _classSummaries = [];

  String _studentMgmtFilter = 'all';
  String? _selectedGradeFilter;
  String? _selectedSectionFilter;
  String? _expandedClassKey;

  static const List<String> _gradeOptions = ['7', '8', '9', '10'];
  static const List<String> _sectionOptions = [
    'orchid',
    'tulips',
    'daffodil',
    'hibiscus',
  ];

  @override
  void initState() {
    super.initState();
    _localBottomNavController = BottomNavController(
      items: const [
        NavItem(title: 'Home', icon: Icons.home, route: '/teacher'),
        NavItem(title: 'Quiz', icon: Icons.quiz, route: '/teacher_quiz'),
        NavItem(
          title: 'Analytics',
          icon: Icons.trending_up,
          route: '/progress',
        ),
        NavItem(
          title: 'Notifications',
          icon: Icons.notifications,
          route: '/teacher_notifications',
        ),
      ],
      initialIndex: 0,
    );
    _localBottomNavController.index.addListener(_handleLocalNavTap);
    _loadTeacherData();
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
    if (route.isEmpty || route == '/teacher') {
      return;
    }

    _isHandlingNavTap = true;
    try {
      if (route == '/teacher_notifications') {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => NotificationPage(
              bottomNavController: _localBottomNavController,
            ),
          ),
        );
      } else {
        await Navigator.of(context).pushNamed(route);
      }
      if (!mounted) {
        return;
      }
      _localBottomNavController.setIndex(0);
      await _loadTeacherData();
    } finally {
      _isHandlingNavTap = false;
    }
  }

  Future<void> _loadTeacherData() async {
    setState(() => _isLoading = true);

    final authController = Provider.of<AuthController>(context, listen: false);
    final currentUser = await authController.currentUser;
    final pending = await _approvalRepo.getPendingApprovals();
    final completed = await _dbHelper.getCompletedApprovalsCountForToday();
    final pendingCount = await _dbHelper.getPendingApprovalsCount();

    final students = await _studentRepo.getUsersByRole('Student');
    students.sort(_compareStudents);

    final studentByUid = <String, AppUser>{for (final s in students) s.uid: s};
    for (final approval in pending) {
      if (studentByUid.containsKey(approval.userId)) {
        continue;
      }
      final student = await _studentRepo.getUser(approval.userId);
      if (student != null) {
        studentByUid[student.uid] = student;
      }
    }

    final performance = await _buildStudentPerformance(students);
    final summaries = await _buildClassSummaries(students);

    if (!mounted) {
      return;
    }

    setState(() {
      _teacherName = (currentUser?.name.isNotEmpty ?? false)
          ? currentUser!.name
          : 'Teacher';
      _teacherEmail = currentUser?.email ?? '';
      _teacherRole = currentUser?.role ?? 'Teacher';
      _completedTasks = completed;
      _notificationCount = pendingCount;
      _pendingVerification = pendingCount;
      _pendingApprovals = pending;
      _studentByUid = studentByUid;
      _studentPerformance = performance;
      _classSummaries = summaries;
      _isLoading = false;
    });
  }

  Future<List<_StudentPerformance>> _buildStudentPerformance(
    List<AppUser> students,
  ) async {
    final list = <_StudentPerformance>[];
    for (final student in students) {
      final scores = await _dbHelper.getUserQuizScores(student.uid);
      final meals = await _dbHelper.getUserMealsThisWeek(student.uid);

      double quizAverage = 0;
      if (scores.isNotEmpty) {
        final values = scores
            .map((score) => (score['percentage'] as num?)?.toDouble() ?? 0)
            .toList();
        final sum = values.fold<double>(0, (prev, val) => prev + val);
        quizAverage = sum / values.length;
      }

      final perf = quizAverage >= 90
          ? 'Excellent'
          : (quizAverage >= 75 ? 'Good' : 'Bad');

      list.add(
        _StudentPerformance(
          student: student,
          quizAverage: quizAverage,
          mealsLogged: meals.length,
          performance: perf,
        ),
      );
    }
    return list;
  }

  int _compareStudents(AppUser a, AppUser b) {
    final aGrade = int.tryParse((a.grade ?? '').trim()) ?? 999;
    final bGrade = int.tryParse((b.grade ?? '').trim()) ?? 999;
    if (aGrade != bGrade) {
      return aGrade.compareTo(bGrade);
    }

    final aSection = (a.section ?? '').toLowerCase();
    final bSection = (b.section ?? '').toLowerCase();
    final sectionCompare = aSection.compareTo(bSection);
    if (sectionCompare != 0) {
      return sectionCompare;
    }

    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  Future<List<_ClassSummary>> _buildClassSummaries(
    List<AppUser> students,
  ) async {
    final grouped = <String, List<AppUser>>{};

    for (final student in students) {
      final grade = _normalizeGrade(student.grade);
      final section = _normalizeSection(student.section);
      final key = 'grade:$grade|section:$section';
      grouped.putIfAbsent(key, () => []).add(student);
    }

    final summaries = <_ClassSummary>[];

    for (final entry in grouped.entries) {
      final studentsInClass = entry.value;
      if (studentsInClass.isEmpty) {
        continue;
      }

      final grade = _normalizeGrade(studentsInClass.first.grade);
      final section = _normalizeSection(studentsInClass.first.section);

      double totalWellness = 0;
      DateTime? latestUpdate;

      for (final student in studentsInClass) {
        final scores = await _dbHelper.getUserQuizScores(student.uid);
        final meals = await _dbHelper.getUserMealsThisWeek(student.uid);

        final quizAverage = scores.isEmpty
            ? 0.0
            : scores
                      .map(
                        (score) =>
                            (score['percentage'] as num?)?.toDouble() ?? 0,
                      )
                      .reduce((a, b) => a + b) /
                  scores.length;

        final mealScore = (meals.length * 10).clamp(0, 100).toDouble();
        final wellness = (quizAverage * 0.7) + (mealScore * 0.3);
        totalWellness += wellness;

        DateTime? latestQuiz;
        if (scores.isNotEmpty) {
          final raw = scores.first['timestamp'] as String?;
          latestQuiz = raw == null ? null : DateTime.tryParse(raw);
        }

        DateTime? latestMeal;
        if (meals.isNotEmpty) {
          final raw = meals.first['timestamp'] as String?;
          latestMeal = raw == null ? null : DateTime.tryParse(raw);
        }

        final candidate = [latestQuiz, latestMeal]
            .whereType<DateTime>()
            .fold<DateTime?>(null, (latest, date) {
              if (latest == null) {
                return date;
              }
              return date.isAfter(latest) ? date : latest;
            });

        if (candidate != null) {
          latestUpdate = latestUpdate == null || candidate.isAfter(latestUpdate)
              ? candidate
              : latestUpdate;
        }
      }

      final averageWellness = totalWellness / studentsInClass.length;
      studentsInClass.sort(_compareStudents);

      summaries.add(
        _ClassSummary(
          key: entry.key,
          grade: grade,
          section: section,
          students: studentsInClass,
          averageWellness: averageWellness,
          lastUpdated: latestUpdate,
        ),
      );
    }

    summaries.sort((a, b) {
      final aGrade = int.tryParse(a.grade) ?? 999;
      final bGrade = int.tryParse(b.grade) ?? 999;
      if (aGrade != bGrade) {
        return aGrade.compareTo(bGrade);
      }
      return a.section.compareTo(b.section);
    });

    return summaries;
  }

  String _normalizeGrade(String? grade) {
    final value = grade?.trim() ?? '';
    if (_gradeOptions.contains(value)) {
      return value;
    }
    return '7';
  }

  String _normalizeSection(String? section) {
    final value = section?.trim().toLowerCase() ?? '';
    if (_sectionOptions.contains(value)) {
      return value;
    }
    return _sectionOptions.first;
  }

  static String _sectionFromGrade(String grade) {
    const map = {
      '7': 'orchid',
      '8': 'tulips',
      '9': 'daffodil',
      '10': 'hibiscus',
    };
    return map[grade] ?? 'orchid';
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  String _wellnessLabel(double score) {
    if (score >= 85) {
      return 'Good';
    }
    if (score >= 60) {
      return 'Moderate';
    }
    return 'Needs Attention';
  }

  String _formatLastUpdate(DateTime? lastUpdated) {
    if (lastUpdated == null) {
      return 'No records yet';
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(
      lastUpdated.year,
      lastUpdated.month,
      lastUpdated.day,
    );
    final dayDiff = today.difference(target).inDays;

    final dayLabel = dayDiff <= 0
        ? 'Today'
        : (dayDiff == 1
              ? 'Yesterday'
              : '${lastUpdated.month}/${lastUpdated.day}/${lastUpdated.year}');

    final hour = lastUpdated.hour > 12
        ? lastUpdated.hour - 12
        : (lastUpdated.hour == 0 ? 12 : lastUpdated.hour);
    final minute = lastUpdated.minute.toString().padLeft(2, '0');
    final suffix = lastUpdated.hour >= 12 ? 'PM' : 'AM';

    return '$dayLabel, $hour:$minute $suffix';
  }

  List<PendingApproval> _visibleApprovals() {
    if (_showAllFood) {
      return _pendingApprovals;
    }
    return _pendingApprovals.take(3).toList();
  }

  List<_StudentPerformance> _visiblePerformance() {
    if (_showAllPerf) {
      return _studentPerformance;
    }
    return _studentPerformance.take(3).toList();
  }

  String _studentNameByUid(String uid) {
    final student = _studentByUid[uid];
    if (student != null) {
      return _displayName(student.name);
    }
    return 'Student';
  }

  String _displayName(String? value, {String fallback = 'Student'}) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _studentGradeSectionByUid(String uid) {
    final student = _studentByUid[uid];
    if (student != null) {
      final grade = (student.grade ?? '').trim();
      final section = (student.section ?? '').trim();
      if (grade.isEmpty && section.isEmpty) {
        return 'Grade - • Section -';
      }
      return 'Grade ${grade.isEmpty ? '-' : grade} • Section ${section.isEmpty ? '-' : section}';
    }
    return 'Grade - • Section -';
  }

  Future<void> _approve(int id) async {
    await _approvalRepo.approveMeal(id);
    await _loadTeacherData();
  }

  Future<void> _reject(int id) async {
    await _approvalRepo.rejectMeal(id);
    await _loadTeacherData();
  }

  Future<String?> _pickFilterOption({
    required String title,
    required List<String> options,
    required String? selected,
    Map<String, String>? displayLabels,
  }) async {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              ...options.map((option) {
                final active = option == selected;
                return ListTile(
                  title: Text(displayLabels?[option] ?? option),
                  trailing: active
                      ? const Icon(Icons.check, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.of(context).pop(option),
                );
              }),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStudentManagementCard() {
    final visibleClasses = _classSummaries.where((summary) {
      if (_studentMgmtFilter == 'grade' && _selectedGradeFilter != null) {
        return summary.grade == _selectedGradeFilter;
      }
      if (_studentMgmtFilter == 'section' && _selectedSectionFilter != null) {
        return summary.section == _selectedSectionFilter;
      }
      return true;
    }).toList();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF5F2ED),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE9E0D6)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Profile',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2D2416),
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showAddStudentDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.person_add, size: 18),
                label: const Text(
                  'Add Profile',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _FilterChip(
                label: 'All',
                active: _studentMgmtFilter == 'all',
                onTap: () {
                  setState(() {
                    _studentMgmtFilter = 'all';
                    _selectedGradeFilter = null;
                    _selectedSectionFilter = null;
                    _expandedClassKey = null;
                  });
                },
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: _selectedGradeFilter == null
                    ? 'Grade ▾'
                    : 'Grade $_selectedGradeFilter - ${_capitalize(_sectionFromGrade(_selectedGradeFilter!))} ▾',
                active: _studentMgmtFilter == 'grade',
                onTap: () async {
                  final selected = await _pickFilterOption(
                    title: 'Select Grade',
                    options: _gradeOptions,
                    selected: _selectedGradeFilter,
                    displayLabels: const {
                      '7': 'Grade 7 - Orchid',
                      '8': 'Grade 8 - Tulips',
                      '9': 'Grade 9 - Daffodil',
                      '10': 'Grade 10 - Hibiscus',
                    },
                  );
                  if (!mounted || selected == null) {
                    return;
                  }
                  setState(() {
                    _studentMgmtFilter = 'grade';
                    _selectedGradeFilter = selected;
                    _selectedSectionFilter = null;
                    _expandedClassKey = null;
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (visibleClasses.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFECE7DF)),
              ),
              child: const Text(
                'No classes match your filter.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            ...visibleClasses.map((summary) {
              final expanded = _expandedClassKey == summary.key;
              final wellnessLabel = _wellnessLabel(summary.averageWellness);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFECE7DF)),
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
                      'Grade ${summary.grade}– ${summary.section}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2D2416),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Students: ${summary.students.length}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF2D2416),
                        ),
                        children: [
                          const TextSpan(text: 'Average Wellness: '),
                          TextSpan(
                            text:
                                '${summary.averageWellness.toStringAsFixed(0)} ',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          TextSpan(
                            text: '($wellnessLabel)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE67E22),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 5),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                        children: [
                          const TextSpan(text: 'Last update: '),
                          TextSpan(
                            text: _formatLastUpdate(summary.lastUpdated),
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _expandedClassKey = expanded ? null : summary.key;
                          });
                        },
                        child: Text(
                          expanded ? 'Hide Students' : 'View Students',
                        ),
                      ),
                    ),
                    if (expanded) ...[
                      const SizedBox(height: 12),
                      ...summary.students.map((student) {
                        return InkWell(
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    TeacherStudentProfilePage(student: student),
                              ),
                            );
                            if (!mounted) {
                              return;
                            }
                            await _loadTeacherData();
                          },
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
                              border: Border.all(
                                color: const Color(0xFFE8E0D6),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _displayName(student.name),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF2D2416),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Grade ${_normalizeGrade(student.grade)} • Section ${_normalizeSection(student.section)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  icon: const Icon(
                                    Icons.more_vert,
                                    color: AppColors.textSecondary,
                                  ),
                                  onSelected: (value) async {
                                    if (value == 'edit') {
                                      await _showEditStudentDialog(student);
                                      return;
                                    }
                                    if (value == 'delete') {
                                      await _confirmDeleteStudent(student);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem<String>(
                                      value: 'edit',
                                      child: Text('Edit Profile'),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'delete',
                                      child: Text('Delete Profile'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveController =
        widget.bottomNavController ?? _localBottomNavController;

    final appBar = AppTopBar(
      title: 'Teacher Dashboard',
      controller: effectiveController,
      showBack: false,
      showNotification: false,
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
            value: 'teacher_info',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _displayName(_teacherName, fallback: 'Teacher'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2D2416),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _teacherEmail.isEmpty
                      ? _teacherRole
                      : '$_teacherRole • $_teacherEmail',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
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

    final body = _isLoading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _loadTeacherData,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Text(
                  'Hi, ${_displayName(_teacherName, fallback: 'Teacher')} 👋',
                  style: const TextStyle(
                    fontFamily: 'Pacifico',
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 4),
                const SizedBox(height: 8),
                Text(
                  'Role: $_teacherRole${_teacherEmail.isNotEmpty ? ' • $_teacherEmail' : ''}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  "Today's Summary",
                  style: TextStyle(
                    fontFamily: 'Pacifico',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _StatCard(
                      icon: '✅',
                      value: '$_completedTasks',
                      label: 'Completed Tasks',
                      accent: const Color(0xFF2EAA6E),
                    ),
                    const SizedBox(width: 8),
                    _StatCard(
                      icon: '🔔',
                      value: '$_notificationCount',
                      label: 'Notifications',
                      accent: const Color(0xFFE8901A),
                    ),
                    const SizedBox(width: 8),
                    _StatCard(
                      icon: null,
                      value: '$_pendingVerification',
                      label: 'Pending Verification',
                      accent: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                _cardContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Pending Food Verifications',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => Navigator.of(
                              context,
                            ).pushNamed('/meal_approvals'),
                            child: const Text('View All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_pendingApprovals.isEmpty)
                        const Text(
                          'No pending food verifications.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else
                        ..._visibleApprovals().map((approval) {
                          return _FoodItem(
                            studentName: _studentNameByUid(approval.userId),
                            gradeSection: _studentGradeSectionByUid(
                              approval.userId,
                            ),
                            food: approval.foodName,
                            mealType: approval.mealType,
                            healthy:
                                approval.healthClassification.toLowerCase() ==
                                'healthy',
                            onApprove: approval.id == null
                                ? null
                                : () => _approve(approval.id!),
                            onReject: approval.id == null
                                ? null
                                : () => _reject(approval.id!),
                          );
                        }),
                      if (_pendingApprovals.length > 3)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () =>
                                setState(() => _showAllFood = !_showAllFood),
                            child: Text(
                              _showAllFood ? 'Show less ▲' : 'View more ▼',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                _cardContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Student Performance',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_studentPerformance.isEmpty)
                        const Text(
                          'No student performance data yet.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        )
                      else
                        ..._visiblePerformance().map(
                          (item) => _PerformanceItem(
                            studentName: _displayName(item.student.name),
                            gradeSection:
                                'Grade ${_normalizeGrade(item.student.grade)} • Section ${_normalizeSection(item.student.section)}',
                            quiz: item.quizAverage,
                            meals: item.mealsLogged,
                            performance: item.performance,
                          ),
                        ),
                      if (_studentPerformance.length > 3)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () =>
                                setState(() => _showAllPerf = !_showAllPerf),
                            child: Text(
                              _showAllPerf ? 'Show less ▲' : 'View more ▼',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                _buildStudentManagementCard(),
                const SizedBox(height: 16),

                _ActionButton(
                  icon: '📨',
                  title: 'Send Reminders',
                  subtitle: 'Notify students about events',
                  onTap: () => Navigator.of(context).pushNamed('/teacher_quiz'),
                ),
                const SizedBox(height: 10),
                _ActionButton(
                  icon: '📋',
                  title: 'Check Pending Food Verification',
                  subtitle: 'Verify student meal entries',
                  onTap: () =>
                      Navigator.of(context).pushNamed('/meal_approvals'),
                ),
                const SizedBox(height: 10),
                _ActionButton(
                  icon: '💡',
                  title: 'Post Health Tips',
                  subtitle: 'Share healthy lifestyle advice',
                  onTap: () => Navigator.of(context).pushNamed('/teacher_quiz'),
                ),
              ],
            ),
          );

    return PopScope(
      canPop: false,
      child: BaseScaffold(
        controller: effectiveController,
        appBar: appBar,
        body: body,
        showBottomNav: true,
      ),
    );
  }

  Future<void> _showAddStudentDialog() async {
    final auth = Provider.of<AuthController>(context, listen: false);

    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    String selectedGrade = _gradeOptions.first;
    bool obscurePassword = true;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, dialogSetState) {
            return AlertDialog(
              title: const Text(
                'Add Student',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Create a login account for a student. Share the email and password with the student so they can log in.',
                      style: TextStyle(fontSize: 13, color: Color(0xFF7A675A)),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        hintText: 'e.g. Juan dela Cruz',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        hintText: 'e.g. juan@example.com',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        hintText: 'Min. 6 characters',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 20,
                          ),
                          onPressed: () => dialogSetState(
                            () => obscurePassword = !obscurePassword,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedGrade,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Grade',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _gradeOptions
                          .map(
                            (g) => DropdownMenuItem(
                              value: g,
                              child: Text(g),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) dialogSetState(() => selectedGrade = v);
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Section: ${_capitalize(_sectionFromGrade(selectedGrade))}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7A675A),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final email = emailController.text.trim();
                    final password = passwordController.text;

                    if (name.isEmpty) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(content: Text('Name is required.')),
                      );
                      return;
                    }
                    if (email.isEmpty ||
                        !RegExp(
                          r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                        ).hasMatch(email)) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text('Enter a valid email address.'),
                        ),
                      );
                      return;
                    }
                    if (password.length < 6) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Password must be at least 6 characters.',
                          ),
                        ),
                      );
                      return;
                    }

                    try {
                      await auth.createStudentAccount(
                        name: name,
                        email: email,
                        password: password,
                        grade: selectedGrade,
                        section: _sectionFromGrade(selectedGrade),
                      );
                      if (!mounted) return;
                      Navigator.of(this.context).pop();
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Student account created for $name. They can log in with $email.',
                          ),
                        ),
                      );
                      await _loadTeacherData();
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Failed to create account. Check internet, use a unique email, and try again.\n$e',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Create Account'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
  }

  Future<void> _showEditStudentDialog(AppUser student) async {
    // Capture auth before async gap to avoid use-of-BuildContext-across-async.
    final auth = Provider.of<AuthController>(context, listen: false);

    final nameController = TextEditingController(text: student.name);
    String selectedGrade = _normalizeGrade(student.grade);
    String selectedSection = _normalizeSection(student.section);

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, dialogSetState) {
            return AlertDialog(
              title: const Text('Edit Student Profile'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedGrade,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Grade'),
                      items: _gradeOptions
                          .map(
                            (grade) => DropdownMenuItem<String>(
                              value: grade,
                              child: Text(grade),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        dialogSetState(() => selectedGrade = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedSection,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Section'),
                      items: _sectionOptions
                          .map(
                            (section) => DropdownMenuItem<String>(
                              value: section,
                              child: Text(section),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        dialogSetState(() => selectedSection = value);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final updatedName = nameController.text.trim();
                    if (updatedName.isEmpty) {
                      return;
                    }

                    await auth.updateStudentProfile(
                      AppUser(
                        uid: student.uid,
                        name: updatedName,
                        email: student.email,
                        role: 'Student',
                        grade: selectedGrade,
                        section: selectedSection,
                      ),
                    );

                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                    await _loadTeacherData();
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteStudent(AppUser student) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Student Profile'),
          content: Text(
            'Delete ${student.name}? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD63B3B),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) {
      return;
    }

    await _dbHelper.deleteUser(student.uid);
    if (!mounted) {
      return;
    }
    await _loadTeacherData();
  }

  Widget _cardContainer({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF0E8E0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14C0582A),
            blurRadius: 12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }
}

class _StudentPerformance {
  final AppUser student;
  final double quizAverage;
  final int mealsLogged;
  final String performance;

  const _StudentPerformance({
    required this.student,
    required this.quizAverage,
    required this.mealsLogged,
    required this.performance,
  });
}

class _StatCard extends StatelessWidget {
  final String? icon;
  final String value;
  final String label;
  final Color accent;

  const _StatCard({
    this.icon,
    required this.value,
    required this.label,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF0E8E0)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          children: [
            if (icon != null) ...[
              Text(icon!, style: const TextStyle(fontSize: 22)),
              const SizedBox(height: 8),
            ] else
              const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: Color(0xFF2A1A0E),
                height: 1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodItem extends StatelessWidget {
  final String studentName;
  final String gradeSection;
  final String food;
  final String mealType;
  final bool healthy;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  const _FoodItem({
    required this.studentName,
    required this.gradeSection,
    required this.food,
    required this.mealType,
    required this.healthy,
    this.onApprove,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF5EDE8))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  studentName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFF2A1A0E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  gradeSection,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$food • $mealType',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: healthy
                  ? const Color(0xFFE8F8F0)
                  : const Color(0xFFFDE8E8),
            ),
            child: Text(
              healthy ? 'Healthy' : 'Unhealthy',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: healthy
                    ? const Color(0xFF2EAA6E)
                    : const Color(0xFFD63B3B),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: onApprove,
            icon: const Icon(Icons.check, size: 18),
          ),
          IconButton(
            onPressed: onReject,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}

class _PerformanceItem extends StatelessWidget {
  final String studentName;
  final String gradeSection;
  final double quiz;
  final int meals;
  final String performance;

  const _PerformanceItem({
    required this.studentName,
    required this.gradeSection,
    required this.quiz,
    required this.meals,
    required this.performance,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF5EDE8))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  studentName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFF2A1A0E),
                  ),
                ),
                Text(
                  gradeSection,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Quiz ${quiz.toStringAsFixed(0)}% • Meals $meals',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: const Color(0xFFE8F8F0),
            ),
            child: Text(
              performance,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2EAA6E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatefulWidget {
  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        transform: Matrix4.translationValues(0, _pressed ? 0 : -1, 0),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: _pressed ? AppColors.primaryDark : AppColors.primary,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: _pressed
                  ? const Color(0x59C0582A)
                  : const Color(0x33C0582A),
              blurRadius: _pressed ? 20 : 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.white.withValues(alpha: 0.2),
              ),
              alignment: Alignment.center,
              child: Text(widget.icon, style: const TextStyle(fontSize: 18)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    widget.subtitle,
                    style: const TextStyle(
                      color: Color(0xB3FFFFFF),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              '›',
              style: TextStyle(fontSize: 18, color: Color(0xCCFFFFFF)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassSummary {
  final String key;
  final String grade;
  final String section;
  final List<AppUser> students;
  final double averageWellness;
  final DateTime? lastUpdated;

  const _ClassSummary({
    required this.key,
    required this.grade,
    required this.section,
    required this.students,
    required this.averageWellness,
    required this.lastUpdated,
  });
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback? onTap;

  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? AppColors.primary : const Color(0xFFC8BFB0),
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: active ? AppColors.primary : AppColors.muted,
          ),
        ),
      ),
    );
  }
}
