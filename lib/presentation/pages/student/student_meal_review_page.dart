import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../controllers/bottom_nav_controller.dart';
import '../../../data/datasources/sqlite/database_helper.dart';
import '../../../data/repositories/meal_approval_repository.dart';
import '../../../data/models/meal.dart';
import '../../../data/models/nav_item.dart';
import '../../../data/models/pending_approval.dart';
import '../../../core/widgets/base_scaffold.dart';

class StudentMealReviewPage extends StatefulWidget {
  final String userId;

  const StudentMealReviewPage({super.key, required this.userId});

  @override
  State<StudentMealReviewPage> createState() => _StudentMealReviewPageState();
}

class _StudentMealReviewPageState extends State<StudentMealReviewPage> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  final MealApprovalRepository _approvalRepo = MealApprovalRepository();
  late final BottomNavController _bottomNavController;
  bool _isNavigating = false;
  bool _isLoading = true;

  List<Meal> _approvedMeals = [];
  List<PendingApproval> _pendingApprovals = [];
  List<PendingApproval> _rejectedApprovals = [];

  int _tabIndex = 0;
  _TimeFilter _timeFilter = _TimeFilter.all;

  static const List<String> _tabs = [
    'All',
    'Breakfast',
    'Lunch',
    'Snacks',
    'Dinner',
  ];

  @override
  void initState() {
    super.initState();
    _bottomNavController = BottomNavController(
      items: const [
        NavItem(title: 'Home', icon: Icons.home, route: '/student'),
        NavItem(title: 'Log Meal', icon: Icons.restaurant, route: '/log_meal'),
        NavItem(title: 'Learn', icon: Icons.menu_book, route: '/learn'),
        NavItem(title: 'Quiz', icon: Icons.quiz, route: '/quiz'),
        NavItem(title: 'Progress', icon: Icons.trending_up, route: '/progress'),
      ],
      initialIndex: 1,
    );
    _bottomNavController.index.addListener(_handleBottomNavTap);
    _loadMeals();
  }

  @override
  void dispose() {
    _bottomNavController.index.removeListener(_handleBottomNavTap);
    _bottomNavController.dispose();
    super.dispose();
  }

  Future<void> _handleBottomNavTap() async {
    if (!mounted || _isNavigating) return;

    final route =
        _bottomNavController.items[_bottomNavController.index.value].route;
    if (route.isEmpty) return;

    _isNavigating = true;
    try {
      Navigator.of(context).pushReplacementNamed(route);
    } finally {
      _isNavigating = false;
    }
  }

  Future<void> _loadMeals() async {
    setState(() => _isLoading = true);
    final approved = await _dbHelper.getMeals(widget.userId);
    final pending = await _dbHelper.getUserPendingApprovals(widget.userId);
    final rejected = await _dbHelper.getUserRejectedApprovals(widget.userId);

    if (!mounted) return;
    setState(() {
      _approvedMeals = approved;
      _pendingApprovals = pending;
      _rejectedApprovals = rejected;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return BaseScaffold(
      controller: _bottomNavController,
      showBottomNav: false,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(context),
            _buildTabs(),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _loadMeals,
                      child: _buildContent(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Row(
        children: [
          _circleIconButton(
            icon: Icons.arrow_back,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const Expanded(
            child: Center(
              child: Text(
                'Log Meal',
                style: TextStyle(
                  fontFamily: 'Pacifico',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A1A),
                ),
              ),
            ),
          ),
          const SizedBox(width: 36, height: 36),
        ],
      ),
    );
  }

  Widget _circleIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFDDDDDD), width: 1.5),
        ),
        child: Icon(icon, color: const Color(0xFF333333), size: 20),
      ),
    );
  }

  Widget _buildTabs() {
    return Container(
      color: Colors.white,
      child: Row(
        children: List.generate(_tabs.length, (index) {
          final active = _tabIndex == index;
          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _tabIndex = index),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: active
                          ? const Color(0xFFE8692A)
                          : const Color(0xFFEEEEEE),
                      width: active ? 2.5 : 1,
                    ),
                  ),
                ),
                child: Text(
                  _tabs[index],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active
                        ? const Color(0xFFE8692A)
                        : const Color(0xFF999999),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildContent() {
    final filtered = _filteredMeals();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      children: [
        const Text(
          'Meal History',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1A1A1A),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Food List',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1A1A1A),
              ),
            ),
            _chipAction('Sort'),
            _chipAction('Filter'),
            _squareAction(Icons.edit_outlined),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _timeFilterChip(_TimeFilter.all, 'All Time'),
              const SizedBox(width: 8),
              _timeFilterChip(_TimeFilter.last30Days, 'Last 30 Days'),
              const SizedBox(width: 8),
              _timeFilterChip(_TimeFilter.last7Days, 'Last 7 Days'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          _buildEmptyState()
        else
          ..._buildGroupedSections(filtered),
      ],
    );
  }

  Widget _chipAction(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFDDDDDD)),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: Color(0xFF555555)),
      ),
    );
  }

  Widget _squareAction(IconData icon) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFDDDDDD)),
      ),
      child: Icon(icon, size: 14, color: const Color(0xFF555555)),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: const Text(
        'No meal logs found for this filter.',
        style: TextStyle(fontSize: 13, color: Color(0xFF777777)),
      ),
    );
  }

  Widget _timeFilterChip(_TimeFilter value, String label) {
    final selected = _timeFilter == value;
    return ChoiceChip(
      selected: selected,
      label: Text(label),
      onSelected: (_) => setState(() => _timeFilter = value),
      selectedColor: const Color(0xFFFFE0D1),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFF8B3A10) : const Color(0xFF555555),
        fontWeight: FontWeight.w600,
      ),
    );
  }

  List<_MealReviewEntry> _filteredMeals() {
    final entries = <_MealReviewEntry>[
      ..._approvedMeals.map(
        (meal) => _MealReviewEntry(
          sourceMealId: meal.id,
          name: meal.name,
          mealType: _normalizeMealType(meal.type),
          status: _ReviewStatus.verified,
          isHealthy: _healthyFromCalories(meal.calories),
          photoPath: meal.photoPath,
          timestamp: meal.timestamp,
        ),
      ),
      ..._pendingApprovals.map(
        (approval) => _MealReviewEntry(
          name: approval.foodName,
          mealType: _normalizeMealType(approval.mealType),
          status: _ReviewStatus.pending,
          isHealthy: _healthyFromClassification(approval.healthClassification),
          photoPath: approval.photoPath,
          timestamp: approval.submittedAt,
        ),
      ),
      ..._rejectedApprovals.map(
        (approval) => _MealReviewEntry(
          name: approval.foodName,
          mealType: _normalizeMealType(approval.mealType),
          status: _ReviewStatus.rejected,
          isHealthy: _healthyFromClassification(approval.healthClassification),
          photoPath: approval.photoPath,
          timestamp: approval.submittedAt,
        ),
      ),
    ];

    entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final now = DateTime.now();
    final filteredByTime = entries.where((entry) {
      if (_timeFilter == _TimeFilter.all) return true;
      final days = _timeFilter == _TimeFilter.last7Days ? 7 : 30;
      return entry.timestamp.isAfter(now.subtract(Duration(days: days)));
    }).toList();

    final tab = _tabs[_tabIndex].toLowerCase();
    if (tab == 'all') return filteredByTime;

    final expected = tab == 'snacks' ? 'snacks' : tab;
    return filteredByTime
        .where((entry) => entry.mealType.toLowerCase() == expected)
        .toList();
  }

  List<Widget> _buildGroupedSections(List<_MealReviewEntry> entries) {
    final groups = <String, List<_MealReviewEntry>>{};
    for (final entry in entries) {
      groups.putIfAbsent(entry.mealType, () => []).add(entry);
    }

    final order = ['Breakfast', 'Lunch', 'Snacks', 'Dinner'];
    final widgets = <Widget>[];

    for (final mealType in order) {
      final list = groups[mealType] ?? [];
      if (list.isEmpty) continue;

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            mealType,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A1A1A),
            ),
          ),
        ),
      );

      for (var index = 0; index < list.length; index++) {
        widgets.add(_buildMealCard(list[index], index + 1));
      }
    }

    return widgets;
  }

  Widget _buildMealCard(_MealReviewEntry entry, int itemNumber) {
    final pendingStyle =
        entry.status == _ReviewStatus.pending ||
        entry.status == _ReviewStatus.rejected;
    final hasPhoto = entry.photoPath != null && entry.photoPath!.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEEEEEE)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFF5F5F5),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$itemNumber',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF555555),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  entry.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A1A1A),
                  ),
                ),
              ),
              Text(
                _statusText(entry.status),
                style: TextStyle(
                  fontSize: 12,
                  color: _statusColor(entry.status),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: entry.isHealthy
                  ? const Color(0xFF4CAF50)
                  : const Color(0xFFE53935),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              entry.isHealthy ? 'Healthy' : 'Unhealthy',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (pendingStyle) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFF0F0F0))),
              ),
              child: const Text(
                'Note: This meal is under review. You can view the submitted photo and details below.',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF555555),
                  height: 1.5,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Submitted: ${entry.timestamp.month}/${entry.timestamp.day}/${entry.timestamp.year} ${entry.timestamp.hour.toString().padLeft(2, '0')}:${entry.timestamp.minute.toString().padLeft(2, '0')}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
          ),
          if (hasPhoto) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () => _showPhoto(entry.photoPath!),
              borderRadius: BorderRadius.circular(10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  File(entry.photoPath!),
                  width: double.infinity,
                  height: 130,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ],
          if (hasPhoto || pendingStyle) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: hasPhoto
                        ? () => _showPhoto(entry.photoPath!)
                        : null,
                    icon: const Icon(Icons.photo_camera_outlined, size: 16),
                    label: Text(
                      hasPhoto ? 'View Photo' : 'No Photo',
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF444444),
                      side: const BorderSide(color: Color(0xFFDDDDDD)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showDetails(entry),
                    icon: const Icon(Icons.description_outlined, size: 16),
                    label: const Text(
                      'View Details',
                      style: TextStyle(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF444444),
                      side: const BorderSide(color: Color(0xFFDDDDDD)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (entry.status == _ReviewStatus.verified)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _editApprovedMeal(entry),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text(
                    'Edit & Send for Verification',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF444444),
                    side: const BorderSide(color: Color(0xFFDDDDDD)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _editApprovedMeal(_MealReviewEntry entry) async {
    final foodController = TextEditingController(text: entry.name);
    String selectedMealType = entry.mealType;
    File? capturedImage;
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Edit Approved Meal'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: foodController,
                      decoration: const InputDecoration(
                        labelText: 'Food Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedMealType,
                      items: const [
                        DropdownMenuItem(
                          value: 'Breakfast',
                          child: Text('Breakfast'),
                        ),
                        DropdownMenuItem(value: 'Lunch', child: Text('Lunch')),
                        DropdownMenuItem(
                          value: 'Snacks',
                          child: Text('Snacks'),
                        ),
                        DropdownMenuItem(
                          value: 'Dinner',
                          child: Text('Dinner'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() {
                          selectedMealType = value;
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: 'Meal Type',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final image = await ImagePicker().pickImage(
                          source: ImageSource.camera,
                        );
                        if (image == null) return;
                        setDialogState(() {
                          capturedImage = File(image.path);
                        });
                      },
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Take Photo'),
                    ),
                    if (capturedImage != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          capturedImage!,
                          width: double.infinity,
                          height: 140,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final foodName = foodController.text.trim();
                          if (foodName.isEmpty) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter a food name.'),
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                          });

                          try {
                            final classification = entry.isHealthy
                                ? 'Healthy'
                                : 'Moderate';
                            await _approvalRepo.submitMealForApproval(
                              widget.userId,
                              foodName,
                              _toStoredMealType(selectedMealType),
                              0,
                              classification,
                              capturedImage?.path,
                            );

                            if (!mounted) return;
                            Navigator.of(this.context).pop();
                            await _loadMeals();
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Edited meal sent to teacher verification.',
                                ),
                              ),
                            );
                          } finally {
                            if (mounted) {
                              setDialogState(() {
                                isSaving = false;
                              });
                            }
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
    foodController.dispose();
  }

  Future<void> _showPhoto(String path) async {
    final file = File(path);
    final exists = await file.exists();

    if (!exists) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo file is unavailable on this device.'),
        ),
      );
      return;
    }

    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: InteractiveViewer(
            child: Image.file(file, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }

  Future<void> _showDetails(_MealReviewEntry entry) async {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Meal Details'),
        content: Text(
          'Food: ${entry.name}\n'
          'Meal Type: ${entry.mealType}\n'
          'Status: ${_statusText(entry.status)}\n'
          'Classification: ${entry.isHealthy ? 'Healthy' : 'Unhealthy'}\n'
          'Submitted: ${entry.timestamp.toLocal()}',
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

  bool _healthyFromCalories(int calories) => calories <= 450;

  bool _healthyFromClassification(String text) {
    return text.toLowerCase().contains('healthy') &&
        !text.toLowerCase().contains('unhealthy');
  }

  String _normalizeMealType(String type) {
    final value = type.trim().toLowerCase();
    if (value == 'breakfast') return 'Breakfast';
    if (value == 'lunch') return 'Lunch';
    if (value == 'dinner') return 'Dinner';
    if (value == 'snack' ||
        value == 'snacks' ||
        value == 'merienda' ||
        value == 'mirinda') {
      return 'Snacks';
    }
    return 'Snacks';
  }

  String _toStoredMealType(String mealType) {
    final value = mealType.trim().toLowerCase();
    if (value == 'snacks') return 'Snack';
    if (value == 'breakfast') return 'Breakfast';
    if (value == 'lunch') return 'Lunch';
    if (value == 'dinner') return 'Dinner';
    return 'Snack';
  }

  String _statusText(_ReviewStatus status) {
    switch (status) {
      case _ReviewStatus.verified:
        return '✓ Verified';
      case _ReviewStatus.pending:
        return '⏳ Pending Review';
      case _ReviewStatus.rejected:
        return '❌ Rejected';
    }
  }

  Color _statusColor(_ReviewStatus status) {
    switch (status) {
      case _ReviewStatus.verified:
        return const Color(0xFF2E7D32);
      case _ReviewStatus.pending:
      case _ReviewStatus.rejected:
        return const Color(0xFF888888);
    }
  }
}

enum _ReviewStatus { verified, pending, rejected }

enum _TimeFilter { all, last7Days, last30Days }

class _MealReviewEntry {
  final String? sourceMealId;
  final String name;
  final String mealType;
  final _ReviewStatus status;
  final bool isHealthy;
  final String? photoPath;
  final DateTime timestamp;

  _MealReviewEntry({
    this.sourceMealId,
    required this.name,
    required this.mealType,
    required this.status,
    required this.isHealthy,
    required this.timestamp,
    this.photoPath,
  });
}
