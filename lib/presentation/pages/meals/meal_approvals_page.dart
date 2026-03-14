import 'dart:io';
import 'package:flutter/material.dart';
import '../../../data/repositories/meal_approval_repository.dart';
import '../../../data/models/pending_approval.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';

class MealApprovalsPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const MealApprovalsPage({super.key, this.bottomNavController});

  @override
  State<MealApprovalsPage> createState() => _MealApprovalsPageState();
}

class _MealApprovalsPageState extends State<MealApprovalsPage> {
  final MealApprovalRepository _repo = MealApprovalRepository();
  List<PendingApproval> _pendingApprovals = [];
  Map<String, String> _studentNamesByUid = {};
  final Set<int> _selectedApprovalIds = <int>{};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPendingApprovals();
  }

  Future<void> _loadPendingApprovals() async {
    setState(() => _isLoading = true);
    try {
      final approvals = await _repo.getPendingApprovals();
      final names = <String, String>{};
      for (final approval in approvals) {
        if (!names.containsKey(approval.userId)) {
          final user = await _repo.getUser(approval.userId);
          names[approval.userId] = (user?.name.isNotEmpty ?? false)
              ? user!.name
              : 'Student';
        }
      }
      setState(() {
        _pendingApprovals = approvals;
        _studentNamesByUid = names;
        _selectedApprovalIds.removeWhere(
          (id) => !_pendingApprovals.any((approval) => approval.id == id),
        );
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error loading approvals: $e')));
      }
    }
  }

  Future<void> _approveMeal(int approvalId) async {
    try {
      await _repo.approveMeal(approvalId);
      await _loadPendingApprovals();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Meal approved successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error approving meal: $e')));
      }
    }
  }

  Future<void> _rejectMeal(int approvalId) async {
    try {
      await _repo.rejectMeal(approvalId);
      await _loadPendingApprovals();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Meal rejected.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error rejecting meal: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppTopBar(
      title: 'Pending Verifications',
      controller: widget.bottomNavController,
      showNotification: false,
      notificationCount: _pendingApprovals.length,
    );

    if (widget.bottomNavController != null) {
      return BaseScaffold(
        controller: widget.bottomNavController!,
        appBar: appBar,
        body: _buildContent(),
        showBottomNav: true,
      );
    }

    return Scaffold(appBar: appBar, body: _buildContent());
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_pendingApprovals.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'No pending approvals',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              'All meals have been reviewed!',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        _buildToolbar(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadPendingApprovals,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _pendingApprovals.length,
              itemBuilder: (context, index) {
                final approval = _pendingApprovals[index];
                return _buildApprovalCard(approval);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar() {
    final allIds = _pendingApprovals
        .where((approval) => approval.id != null)
        .map((approval) => approval.id!)
        .toSet();
    final allSelected =
        allIds.isNotEmpty && _selectedApprovalIds.containsAll(allIds);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (allSelected) {
                  _selectedApprovalIds.clear();
                } else {
                  _selectedApprovalIds
                    ..clear()
                    ..addAll(allIds);
                }
              });
            },
            child: Row(
              children: [
                _buildCheckBox(allSelected),
                const SizedBox(width: 8),
                const Text(
                  'Select All',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          const Spacer(),
          _toolbarButton('Recent'),
          const SizedBox(width: 8),
          _toolbarIconButton(Icons.filter_alt_outlined),
        ],
      ),
    );
  }

  Widget _toolbarButton(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6F9),
        border: Border.all(color: const Color(0xFFEAEDF3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 4),
          const Icon(Icons.keyboard_arrow_down, size: 16),
        ],
      ),
    );
  }

  Widget _toolbarIconButton(IconData icon) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: const Color(0xFFF4F6F9),
        border: Border.all(color: const Color(0xFFEAEDF3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 18, color: const Color(0xFF555555)),
    );
  }

  Widget _buildApprovalCard(PendingApproval approval) {
    final id = approval.id;
    final isSelected = id != null && _selectedApprovalIds.contains(id);
    final studentName = _studentNamesByUid[approval.userId] ?? 'Student';
    final healthy = approval.healthClassification.toLowerCase() == 'healthy';

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 21,
                  backgroundColor: Colors.blueGrey,
                  child: Text(
                    _initials(studentName),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        studentName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${approval.mealType} • ${_timeOf(approval.submittedAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8A8FA8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    approval.foodName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _statusBadge(healthy),
              ],
            ),
            const SizedBox(height: 10),
            _buildImageArea(approval),
            const SizedBox(height: 12),
            Row(
              children: [
                ElevatedButton(
                  onPressed: id == null ? null : () => _approveMeal(id),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2ECC71),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 9,
                    ),
                  ),
                  child: const Text('Agree'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: id == null ? null : () => _rejectMeal(id),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE74C3C),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 9,
                    ),
                  ),
                  child: const Text('Reject'),
                ),
                const Spacer(),
                InkWell(
                  onTap: id == null
                      ? null
                      : () {
                          setState(() {
                            if (isSelected) {
                              _selectedApprovalIds.remove(id);
                            } else {
                              _selectedApprovalIds.add(id);
                            }
                          });
                        },
                  child: _buildCheckBox(isSelected),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageArea(PendingApproval approval) {
    if (approval.photoPath != null && approval.photoPath!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(approval.photoPath!),
          width: double.infinity,
          height: 180,
          fit: BoxFit.cover,
        ),
      );
    }

    return Container(
      width: double.infinity,
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(
          colors: [Color(0xFFf5a623), Color(0xFFe8461a), Color(0xFF8B0000)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: const Icon(Icons.fastfood, size: 52, color: Colors.white70),
    );
  }

  Widget _statusBadge(bool healthy) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: healthy ? const Color(0xFFE8F8F0) : const Color(0xFFFDE8E6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: healthy ? const Color(0xFFB2EDD0) : const Color(0xFFF5BDB7),
        ),
      ),
      child: Text(
        healthy ? 'Healthy' : 'Unhealthy',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: healthy ? const Color(0xFF1A8A4A) : const Color(0xFFC0392B),
        ),
      ),
    );
  }

  Widget _buildCheckBox(bool checked) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: checked ? const Color(0xFF2ECC71) : Colors.transparent,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: checked ? const Color(0xFF2ECC71) : const Color(0xFFCBD2E0),
          width: 2,
        ),
      ),
      child: checked
          ? const Icon(Icons.check, color: Colors.white, size: 12)
          : null,
    );
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(' ')
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'NA';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }

  String _timeOf(DateTime dt) {
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute $suffix';
  }
}
