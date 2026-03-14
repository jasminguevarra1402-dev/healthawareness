import 'package:flutter/material.dart';

import '../../../data/datasources/sqlite/database_helper.dart';
import '../../../data/repositories/student_repository.dart';
import '../../../data/models/user.dart';

class TeacherStudentProfilePage extends StatefulWidget {
  final AppUser student;

  const TeacherStudentProfilePage({super.key, required this.student});

  @override
  State<TeacherStudentProfilePage> createState() =>
      _TeacherStudentProfilePageState();
}

class _TeacherStudentProfilePageState extends State<TeacherStudentProfilePage> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final StudentRepository _studentRepo = StudentRepository();

  bool _loading = true;
  int _selectedTab = 0;
  AppUser? _studentProfile;

  double _averageScore = 0;
  int _totalArticlesRead = 0;
  int _mealCountLast30Days = 0;
  List<Map<String, dynamic>> _recentActivities = [];
  List<Map<String, dynamic>> _recentMeals = [];
  List<Map<String, dynamic>> _articleReads = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  AppUser get _student => _studentProfile ?? widget.student;

  String get _studentName {
    final name = _student.name.trim();
    return name.isNotEmpty ? name : 'Student';
  }

  String get _studentGrade {
    final grade = (_student.grade ?? '').trim();
    return grade.isNotEmpty ? grade : '-';
  }

  String get _studentSection {
    final section = (_student.section ?? '').trim();
    return section.isNotEmpty ? section : '-';
  }

  Future<void> _loadData() async {
    final refreshedStudent = await _studentRepo.getUser(widget.student.uid);
    final now = DateTime.now();
    final thirtyDaysAgo = now.subtract(const Duration(days: 30));
    final sevenDaysAgo = now.subtract(const Duration(days: 7));

    final results = await Future.wait([
      _studentRepo.getUserAverageScore(widget.student.uid),
      _studentRepo.getUserTotalArticlesRead(widget.student.uid),
      _studentRepo.getUserActivitiesInRange(widget.student.uid, sevenDaysAgo, now),
      _studentRepo.getUserMealsInRange(widget.student.uid, thirtyDaysAgo, now),
      _studentRepo.getUserArticleReads(widget.student.uid),
    ]);

    if (!mounted) return;

    setState(() {
      _studentProfile = refreshedStudent ?? widget.student;
      _averageScore = (results[0] as double);
      _totalArticlesRead = (results[1] as int);
      _recentActivities = (results[2] as List<Map<String, dynamic>>);
      _recentMeals = (results[3] as List<Map<String, dynamic>>);
      _articleReads = (results[4] as List<Map<String, dynamic>>);
      _mealCountLast30Days = _recentMeals.length;
      _loading = false;
    });
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return 'No date';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return '${dt.month}/${dt.day}/${dt.year}';
  }

  Future<void> _sendMessageToStudent() async {
    final controller = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Send Message to $_studentName'),
        content: TextField(
          controller: controller,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Type your message here',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final message = controller.text.trim();
              if (message.isEmpty) return;

              await _dbHelper.saveTeacherPost(
                teacherName: 'Teacher',
                type: 'reminder',
                message: message,
                targetType: 'student',
                targetValue: widget.student.uid,
              );

              if (!context.mounted) return;
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Message sent to $_studentName')),
              );
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  void _showReportPreview() {
    final quiz = _averageScore.toStringAsFixed(1);
    final meals = _mealCountLast30Days;
    final articles = _totalArticlesRead;

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$_studentName Report'),
        content: Text(
          'Quiz Average: $quiz%\n'
          'Meals Logged (30 days): $meals\n'
          'Articles Read: $articles\n'
          'Recent Activities: ${_recentActivities.length}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDF8F4),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFFFDF8F4),
        foregroundColor: const Color(0xFF2A1A0E),
        title: const Text('Student Profile'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProfileHeader(),
                  const SizedBox(height: 12),
                  _buildTabs(),
                  const SizedBox(height: 12),
                  if (_selectedTab == 0) _buildOverviewTab(),
                  if (_selectedTab == 1) _buildMealLogsTab(),
                  if (_selectedTab == 2) _buildLearningTab(),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _sendMessageToStudent,
                          icon: const Icon(Icons.send),
                          label: const Text('Send Message'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _showReportPreview,
                          icon: const Icon(Icons.description),
                          label: const Text('Generate Report'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF1E8DE)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: const Color(0xFFE8F8F0),
            child: Text(
              _studentName.isNotEmpty ? _studentName[0].toUpperCase() : 'S',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2EAA6E),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _studentName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2A1A0E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _student.email,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF7A675A),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F0E8),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Grade $_studentGrade • Section $_studentSection',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF6B5A4F),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    final labels = ['Overview', 'Meal Logs', 'Learning'];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF1E8DE)),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final active = _selectedTab == index;
          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedTab = index),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFE8F8F0) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  labels[index],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: active
                        ? const Color(0xFF2EAA6E)
                        : const Color(0xFF7A675A),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildOverviewTab() {
    final articleScore = (_totalArticlesRead * 10).clamp(0, 100);
    final mealConsistency = ((_mealCountLast30Days / 30) * 100).clamp(0, 100);

    return Column(
      children: [
        _metricCard('Quiz Average', '${_averageScore.toStringAsFixed(1)}%'),
        const SizedBox(height: 8),
        _metricCard(
          'Meal Logging Consistency',
          '${mealConsistency.toStringAsFixed(0)}%',
        ),
        const SizedBox(height: 8),
        _metricCard(
          'Nutrition Learning Score',
          '${articleScore.toStringAsFixed(0)}%',
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF1E8DE)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Recent Activity',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (_recentActivities.isEmpty)
                const Text(
                  'No activity in the last 7 days.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF7A675A)),
                )
              else
                ..._recentActivities.take(5).map((activity) {
                  final type =
                      (activity['activity_type'] as String? ?? 'activity')
                          .replaceAll('_', ' ');
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.circle,
                          size: 6,
                          color: Color(0xFFB79E8A),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${type[0].toUpperCase()}${type.substring(1)} • ${_formatDate(activity['timestamp'] as String?)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMealLogsTab() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF1E8DE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Meal Logs (30 days)',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (_recentMeals.isEmpty)
            const Text(
              'No meals logged in the last 30 days.',
              style: TextStyle(fontSize: 12, color: Color(0xFF7A675A)),
            )
          else
            ..._recentMeals.take(10).map((meal) {
              final mealType = meal['mealType'] as String? ?? 'Meal';
              final status = meal['status'] as String? ?? 'pending';
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  mealType[0].toUpperCase() + mealType.substring(1),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(_formatDate(meal['timestamp'] as String?)),
                trailing: Text(
                  status,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF7A675A),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildLearningTab() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF1E8DE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Articles Read: $_totalArticlesRead',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (_articleReads.isEmpty)
            const Text(
              'No reading activity yet.',
              style: TextStyle(fontSize: 12, color: Color(0xFF7A675A)),
            )
          else
            ..._articleReads.take(10).map((entry) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Article ${entry['articleId'] ?? '-'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(_formatDate(entry['timestamp'] as String?)),
              );
            }),
        ],
      ),
    );
  }

  Widget _metricCard(String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF1E8DE)),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF2A1A0E),
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF2EAA6E),
            ),
          ),
        ],
      ),
    );
  }
}
