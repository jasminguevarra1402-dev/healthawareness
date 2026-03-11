import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/auth_controller.dart';
import '../controllers/bottom_nav_controller.dart';
import '../models/meal.dart';
import '../repositories/meal_repository.dart';
import 'base_scaffold.dart';
import 'widgets/top_app_bar.dart';

class AdminPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const AdminPage({super.key, this.bottomNavController});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final MealRepository _mealRepo = MealRepository();

  List<Meal> _meals = [];
  bool _isLoading = true;
  String _canteenName = 'Canteen';
  String _canteenEmail = '';
  String _canteenRole = 'Canteen';

  final List<String> _canteenCategories = const [
    'lutong meryenda',
    'lutong ulam',
    'chips',
    'beverages',
    'fast foods',
  ];

  @override
  void initState() {
    super.initState();
    _loadMeals();
  }

  Future<void> _loadMeals({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      final auth = Provider.of<AuthController>(context, listen: false);
      final currentUser = await auth.currentUser;
      final meals = await _mealRepo.getMeals('canteen', forceRefresh: true);

      if (!mounted) return;

      setState(() {
        _meals = meals;
        _canteenName = (currentUser?.name.isNotEmpty ?? false)
            ? currentUser!.name
            : 'Canteen';
        _canteenEmail = currentUser?.email ?? '';
        _canteenRole = currentUser?.role ?? 'Canteen';
        if (!silent) _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load meals: $e')));
      }
    } finally {
      if (mounted && !silent) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppTopBar(
      title: 'Canteen Dashboard',
      controller: widget.bottomNavController,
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
        itemBuilder: (context) => const [
          PopupMenuItem<String>(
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

    return PopScope(
      canPop: false,
      child: (widget.bottomNavController != null)
          ? BaseScaffold(
              controller: widget.bottomNavController!,
              appBar: appBar,
              body: _buildAdminContent(context),
              showBottomNav: true,
            )
          : Scaffold(appBar: appBar, body: _buildAdminContent(context)),
    );
  }

  Widget _buildAdminContent(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF8B3A10), Color(0xFFC0582A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromRGBO(139, 58, 16, 0.25),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, $_canteenName',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Manage and update meal options for students quickly.',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _infoChip(Icons.restaurant_menu, '${_meals.length} Meals'),
                    _infoChip(Icons.verified_user, _canteenRole),
                  ],
                ),
                if (_canteenEmail.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Email: $_canteenEmail',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F4EE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFEBDDCF)),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Meal Management',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAddMealDialog(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B3A10),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Meal'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_meals.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFEDE3D8)),
              ),
              child: const Text(
                'No meals found. Add some meals to get started.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _meals.length,
              itemBuilder: (context, index) {
                final meal = _meals[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEDE3D8)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color.fromRGBO(0, 0, 0, 0.05),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    title: Text(
                      meal.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${meal.type} • ${meal.timestamp.toString().split(' ')[0]}',
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () => _showEditMealDialog(context, meal),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () => _showDeleteMealDialog(context, meal),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color.fromRGBO(255, 255, 255, 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color.fromRGBO(255, 255, 255, 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showAddMealDialog(BuildContext context) {
    final nameController = TextEditingController();
    String selectedType = _canteenCategories.first;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add Meal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                maxLines: 1,
                decoration: const InputDecoration(
                  labelText: 'Meal Name',
                  hintText: 'e.g. Chicken Sandwich',
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                decoration: const InputDecoration(labelText: 'Menu Category'),
                items: _canteenCategories
                    .map(
                      (category) => DropdownMenuItem(
                        value: category,
                        child: Text(category),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    selectedType = value ?? _canteenCategories.first,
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
            onPressed: () async {
              final name = nameController.text.trim();
              if (name.isEmpty) {
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Please enter a meal name.')),
                );
                return;
              }

              // Close immediately for faster UX, then persist and refresh.
              Navigator.of(dialogContext).pop();

              final meal = Meal(
                userId: 'canteen',
                name: name,
                type: selectedType,
                calories: 0,
                timestamp: DateTime.now(),
              );

              final savedMeal = await _mealRepo.addMeal(meal);
              if (!mounted) return;

              // Show saved meal (with ID) immediately in the list.
              setState(() {
                _meals = [savedMeal, ..._meals];
              });

              ScaffoldMessenger.of(this.context).showSnackBar(
                const SnackBar(content: Text('Meal added successfully.')),
              );

              // Silent background refresh to confirm DB state.
              await _loadMeals(silent: true);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _showEditMealDialog(BuildContext context, Meal meal) {
    final nameController = TextEditingController(text: meal.name);
    String selectedType = _canteenCategories.contains(meal.type)
        ? meal.type
        : _canteenCategories.first;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Meal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                maxLines: 1,
                decoration: const InputDecoration(labelText: 'Meal Name'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: selectedType,
                decoration: const InputDecoration(labelText: 'Menu Category'),
                items: _canteenCategories
                    .map(
                      (category) => DropdownMenuItem(
                        value: category,
                        child: Text(category),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    selectedType = value ?? _canteenCategories.first,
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
            onPressed: () async {
              final name = nameController.text.trim();
              if (name.isEmpty) {
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(content: Text('Please enter a meal name.')),
                );
                return;
              }
              if (meal.id == null) {
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Cannot edit: meal not yet saved. Try again in a moment.',
                    ),
                  ),
                );
                return;
              }

              // Close immediately for faster UX, then persist and refresh.
              Navigator.of(dialogContext).pop();

              final updatedMeal = meal.copyWith(name: name, type: selectedType);

              // Reflect edit instantly in the list.
              if (mounted) {
                setState(() {
                  _meals = _meals
                      .map((m) => m.id == updatedMeal.id ? updatedMeal : m)
                      .toList();
                });
              }

              await _mealRepo.updateMeal(updatedMeal);
              if (!mounted) return;

              ScaffoldMessenger.of(this.context).showSnackBar(
                const SnackBar(content: Text('Meal updated successfully.')),
              );

              await _loadMeals(silent: true);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  void _showDeleteMealDialog(BuildContext context, Meal meal) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Meal'),
        content: Text('Are you sure you want to delete "${meal.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (meal.id == null) {
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Cannot delete: meal not yet saved. Try again in a moment.',
                    ),
                  ),
                );
                return;
              }

              // Close immediately for faster UX, then persist and refresh.
              Navigator.of(dialogContext).pop();

              // Reflect delete instantly in the list.
              if (mounted) {
                setState(() {
                  _meals = _meals.where((m) => m.id != meal.id).toList();
                });
              }

              await _mealRepo.deleteMeal(meal.id!);
              if (!mounted) return;

              ScaffoldMessenger.of(this.context).showSnackBar(
                const SnackBar(content: Text('Meal deleted successfully.')),
              );

              await _loadMeals(silent: true);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
