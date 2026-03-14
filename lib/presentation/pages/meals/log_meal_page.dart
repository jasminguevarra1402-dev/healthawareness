import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../../data/repositories/meal_approval_repository.dart';
import '../../../data/repositories/meal_repository.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';

class LogMealPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const LogMealPage({super.key, this.bottomNavController});

  @override
  State<LogMealPage> createState() => _LogMealPageState();
}

class _LogMealPageState extends State<LogMealPage> {
  final MealApprovalRepository _approvalRepo = MealApprovalRepository();
  final MealRepository _mealRepo = MealRepository();
  final TextEditingController _foodNameController = TextEditingController();
  final TextEditingController _foodSearchController = TextEditingController();
  final TextEditingController _uncatFoodNameController =
      TextEditingController();

  String _selectedMealType = 'Breakfast';
  String _selectedHealthClassification = 'Uncategorized';
  String _uncatMealType = 'Breakfast';
  String _uncatClassification = 'Uncategorized';
  File? _selectedImage;
  bool _isSubmitting = false;
  bool _showUncategorizedForm = true;
  List<Map<String, String>> _filteredFoods = [];
  List<Map<String, String>> _foodDatabase = [];

  final List<String> _canteenCategories = const [
    'lutong meryenda',
    'lutong ulam',
    'chips',
    'beverages',
    'fast foods',
  ];
  Map<String, List<String>> _canteenFoodsByCategory = {};
  final Map<String, String?> _selectedCanteenFoodByCategory = {};

  final List<String> _mealTypes = ['Breakfast', 'Lunch', 'Snacks', 'Dinner'];
  final List<String> _healthClassifications = [
    'Healthy',
    'Moderate',
    'Unhealthy',
    'Uncategorized',
  ];

  final List<Map<String, String>> _defaultFoodDatabase = [
    {'name': 'Apple', 'classification': 'Healthy'},
    {'name': 'Banana', 'classification': 'Healthy'},
    {'name': 'Orange', 'classification': 'Healthy'},
    {'name': 'Chicken Breast', 'classification': 'Healthy'},
    {'name': 'Boiled Egg', 'classification': 'Healthy'},
    {'name': 'White Rice', 'classification': 'Moderate'},
    {'name': 'Fried Rice', 'classification': 'Moderate'},
    {'name': 'Burger', 'classification': 'Unhealthy'},
    {'name': 'Pizza', 'classification': 'Unhealthy'},
    {'name': 'Fries', 'classification': 'Unhealthy'},
    {'name': 'Salad', 'classification': 'Healthy'},
    {'name': 'Milk', 'classification': 'Moderate'},
    {'name': 'Bread', 'classification': 'Moderate'},
    {'name': 'Fish', 'classification': 'Healthy'},
    {'name': 'Noodles', 'classification': 'Moderate'},
  ];

  @override
  void initState() {
    super.initState();
    _loadFoodDatabase();
    _foodSearchController.addListener(_onSearchChanged);
  }

  Future<void> _loadFoodDatabase() async {
    final canteenMeals = await _mealRepo.getMeals('canteen');
    final menuMap = {
      for (final category in _canteenCategories) category: <String>[],
    };

    final foods = <Map<String, String>>[..._defaultFoodDatabase];

    for (final meal in canteenMeals) {
      final category = _normalizeCanteenCategory(meal.type);
      menuMap[category]!.add(meal.name);
      foods.add({
        'name': meal.name,
        'classification': _classificationFromCategory(category),
        'category': category,
      });
    }

    for (final category in menuMap.keys) {
      menuMap[category] = menuMap[category]!.toSet().toList()..sort();
      _selectedCanteenFoodByCategory.putIfAbsent(category, () => null);
    }

    if (!mounted) return;
    setState(() {
      _canteenFoodsByCategory = menuMap;
      _foodDatabase = foods;
      _filteredFoods = List<Map<String, String>>.from(foods);
    });
  }

  String _classificationFromCategory(String category) {
    switch (category) {
      case 'lutong meryenda':
      case 'lutong ulam':
        return 'Moderate';
      case 'chips':
      case 'fast foods':
        return 'Unhealthy';
      case 'beverages':
        return 'Moderate';
      default:
        return 'Uncategorized';
    }
  }

  String _normalizeCanteenCategory(String rawCategory) {
    final value = rawCategory.trim().toLowerCase();
    if (_canteenCategories.contains(value)) return value;

    switch (value) {
      case 'breakfast':
      case 'snack':
        return 'lutong meryenda';
      case 'lunch':
      case 'dinner':
        return 'lutong ulam';
      case 'drink':
      case 'drinks':
        return 'beverages';
      case 'chip':
        return 'chips';
      default:
        return 'fast foods';
    }
  }

  @override
  void dispose() {
    _foodNameController.dispose();
    _uncatFoodNameController.dispose();
    _foodSearchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _foodSearchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredFoods = List<Map<String, String>>.from(_foodDatabase);
        return;
      }
      _filteredFoods = _foodDatabase.where((food) {
        final name = (food['name'] ?? '').toLowerCase();
        return name.contains(query);
      }).toList();
    });
  }

  Future<void> _takePhoto() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.camera);

    if (image != null) {
      setState(() {
        _selectedImage = File(image.path);
      });
    }
  }

  void _selectFood(Map<String, String> food) {
    setState(() {
      _foodNameController.text = food['name'] ?? '';
      _foodSearchController.text = food['name'] ?? '';
      _selectedHealthClassification = food['classification'] ?? 'Uncategorized';
      final category = food['category'];
      if (category != null && category.isNotEmpty) {
        _selectedMealType = _mapCategoryToMealType(category);
        _selectedCanteenFoodByCategory[category] = food['name'];
      }
    });
  }

  String _mapCategoryToMealType(String category) {
    switch (category) {
      case 'lutong ulam':
        return 'Lunch';
      case 'lutong meryenda':
      case 'chips':
      case 'beverages':
        return 'Snacks';
      case 'fast foods':
      default:
        return 'Dinner';
    }
  }

  void _selectCanteenMenuFood(String category, String? foodName) {
    setState(() {
      _selectedCanteenFoodByCategory[category] = foodName;
      if (foodName != null && foodName.isNotEmpty) {
        _foodNameController.text = foodName;
        _foodSearchController.text = foodName;
        _selectedMealType = _mapCategoryToMealType(category);
        _selectedHealthClassification = _classificationFromCategory(category);
      }
    });
  }

  void _applyUncategorizedIfNeeded() {
    final entered = _foodNameController.text.trim().toLowerCase();
    final exists = _foodDatabase.any(
      (food) => (food['name'] ?? '').trim().toLowerCase() == entered,
    );

    if (!exists) {
      _selectedHealthClassification = 'Uncategorized';
    }
  }

  Future<void> _submitMeal() async {
    if (_foodNameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all required fields')),
      );
      return;
    }

    _applyUncategorizedIfNeeded();

    setState(() {
      _isSubmitting = true;
    });

    try {
      final authController = Provider.of<AuthController>(
        context,
        listen: false,
      );
      final user = await authController.currentUser;

      if (user != null && mounted) {
        // Submit meal for approval instead of directly saving
        await _approvalRepo.submitMealForApproval(
          user.uid,
          _foodNameController.text,
          _selectedMealType,
          0,
          _selectedHealthClassification,
          _selectedImage?.path,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Meal submitted for teacher approval!'),
            ),
          );
        }

        // Clear form
        _foodNameController.clear();
        _foodSearchController.clear();
        setState(() {
          _selectedImage = null;
          _selectedMealType = 'Breakfast';
          _selectedHealthClassification = 'Uncategorized';
          for (final category in _selectedCanteenFoodByCategory.keys) {
            _selectedCanteenFoodByCategory[category] = null;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error logging meal: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _submitUncategorizedFood() async {
    if (_uncatFoodNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please enter food name')));
      return;
    }

    setState(() {
      _foodNameController.text = _uncatFoodNameController.text.trim();
      _selectedMealType = _uncatMealType;
      _selectedHealthClassification = _uncatClassification;
    });

    await _submitMeal();
    if (!mounted) return;
    setState(() {
      _uncatFoodNameController.clear();
      _uncatMealType = 'Breakfast';
      _uncatClassification = 'Uncategorized';
      _showUncategorizedForm = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppTopBar(
      title: 'Log Meal',
      controller: widget.bottomNavController,
      showNotification: false,
    );

    if (widget.bottomNavController != null) {
      return BaseScaffold(
        controller: widget.bottomNavController!,
        appBar: appBar,
        body: _buildContent(),
        showBottomNav: false,
      );
    }

    return Scaffold(appBar: appBar, body: _buildContent());
  }

  Widget _buildContent() {
    const brown = Color(0xFF7C3D12);
    const cream = Color(0xFFFEF3C7);
    const bg = Color(0xFFF9F5F0);
    const border = Color(0xFFE5E7EB);
    const muted = Color(0xFF9CA3AF);

    final selectedTags = _selectedMealTags();

    return Container(
      color: bg,
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 170),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCard(
                  label: 'Meal Type',
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedMealType,
                    decoration: _fieldDecoration(),
                    icon: const Icon(Icons.keyboard_arrow_down, color: brown),
                    items: _mealTypes
                        .map(
                          (type) =>
                              DropdownMenuItem(value: type, child: Text(type)),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _selectedMealType = value);
                    },
                  ),
                ),
                const SizedBox(height: 14),
                _buildCard(
                  label: 'Food Search',
                  child: Column(
                    children: [
                      TextField(
                        controller: _foodSearchController,
                        decoration: _fieldDecoration(
                          hint: 'Search for food...',
                          suffixIcon: const Icon(Icons.search, color: muted),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_filteredFoods.isEmpty)
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Food not found. It will be saved as Uncategorized.',
                            style: TextStyle(
                              color: brown,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          height: 120,
                          child: ListView.builder(
                            itemCount: _filteredFoods.length,
                            itemBuilder: (context, index) {
                              final food = _filteredFoods[index];
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  food['name'] ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(food['classification'] ?? ''),
                                onTap: () => _selectFood(food),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildCard(
                  label: 'Quick Add - Canteen Menu',
                  child: Column(
                    children: _canteenCategories.map((category) {
                      final foods = _canteenFoodsByCategory[category] ?? [];
                      final selected = _selectedCanteenFoodByCategory[category];
                      return InkWell(
                        onTap: foods.isEmpty
                            ? null
                            : () => _showCategoryPicker(category),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: category == _canteenCategories.last
                                    ? Colors.transparent
                                    : border,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                height: 28,
                                width: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: cream,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(_categoryEmoji(category)),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  selected ?? _displayCategory(category),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.keyboard_arrow_down,
                                color: foods.isEmpty ? muted : brown,
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),
                _buildCard(
                  label: 'Meal Summary',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: cream,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              selectedTags.length.toString(),
                              style: const TextStyle(
                                color: brown,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: _clearMealSelection,
                            style: IconButton.styleFrom(
                              backgroundColor: cream,
                              minimumSize: const Size(28, 28),
                              padding: EdgeInsets.zero,
                            ),
                            icon: const Icon(Icons.remove, color: brown),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: selectedTags.isEmpty
                            ? [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text('No food selected'),
                                ),
                              ]
                            : selectedTags
                                  .map(
                                    (tag) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: brown,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        tag,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Upload Photo',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: _takePhoto,
                        child: Container(
                          height: 160,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: cream,
                            image: _selectedImage == null
                                ? null
                                : DecorationImage(
                                    image: FileImage(_selectedImage!),
                                    fit: BoxFit.cover,
                                  ),
                          ),
                          child: _selectedImage == null
                              ? const Icon(
                                  Icons.camera_alt,
                                  color: brown,
                                  size: 40,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _showUncategorizedForm = true;
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 46),
                          side: const BorderSide(color: border),
                          foregroundColor: muted,
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Add Uncategorized Food'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildCard(
                  labelWidget: InkWell(
                    onTap: () {
                      setState(
                        () => _showUncategorizedForm = !_showUncategorizedForm,
                      );
                    },
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Uncategorized Food Entry',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Icon(
                          _showUncategorizedForm
                              ? Icons.keyboard_arrow_down
                              : Icons.keyboard_arrow_right,
                          color: muted,
                        ),
                      ],
                    ),
                  ),
                  child: !_showUncategorizedForm
                      ? const SizedBox.shrink()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _uncatFoodNameController,
                              decoration: _fieldDecoration(
                                hint: 'Enter food name',
                                label: 'Food Name',
                              ),
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: _uncatMealType,
                              decoration: _fieldDecoration(label: 'Meal Type'),
                              items: _mealTypes
                                  .map(
                                    (type) => DropdownMenuItem(
                                      value: type,
                                      child: Text(type),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() => _uncatMealType = value);
                              },
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: _uncatClassification,
                              decoration: _fieldDecoration(
                                label: 'Health Classification',
                              ),
                              items: _healthClassifications
                                  .map(
                                    (classification) => DropdownMenuItem(
                                      value: classification,
                                      child: Text(classification),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() => _uncatClassification = value);
                              },
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _takePhoto,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 46),
                                side: const BorderSide(color: border),
                                foregroundColor: muted,
                              ),
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: const Text('Tap to upload'),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : _submitUncategorizedFood,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: brown,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: _isSubmitting
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2.2,
                                        ),
                                      )
                                    : const Text(
                                        'Save Uncategorized Food',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: border)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Pending Teacher Approval',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: muted,
                              ),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: _isSubmitting ? null : _submitMeal,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: brown,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.2,
                                    ),
                                  )
                                : const Text('Submit'),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isSubmitting ? null : _submitMeal,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: brown,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Save Meal',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    String? label,
    Widget? labelWidget,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.06),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (labelWidget != null) ...[
            labelWidget,
            const SizedBox(height: 12),
          ] else if (label != null) ...[
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    String? hint,
    String? label,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFFFFBEB),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB), width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB), width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF7C3D12), width: 1.5),
      ),
    );
  }

  List<String> _selectedMealTags() {
    final tags = <String>{};
    final typed = _foodNameController.text.trim();
    if (typed.isNotEmpty) {
      tags.add(typed);
    }
    for (final food in _selectedCanteenFoodByCategory.values) {
      if (food != null && food.trim().isNotEmpty) {
        tags.add(food.trim());
      }
    }
    return tags.toList();
  }

  void _clearMealSelection() {
    setState(() {
      _foodNameController.clear();
      _foodSearchController.clear();
      _selectedHealthClassification = 'Uncategorized';
      _selectedMealType = 'Breakfast';
      _selectedImage = null;
      for (final category in _selectedCanteenFoodByCategory.keys) {
        _selectedCanteenFoodByCategory[category] = null;
      }
      _filteredFoods = List<Map<String, String>>.from(_foodDatabase);
    });
  }

  String _categoryEmoji(String category) {
    switch (category) {
      case 'lutong meryenda':
        return '🍚';
      case 'lutong ulam':
        return '🍛';
      case 'chips':
        return '🍟';
      case 'beverages':
        return '🥤';
      case 'fast foods':
      default:
        return '🍔';
    }
  }

  String _displayCategory(String category) {
    switch (category) {
      case 'lutong meryenda':
        return 'Lutong Miryenda';
      case 'lutong ulam':
        return 'Lutong Ulam';
      case 'chips':
        return 'Chips';
      case 'beverages':
        return 'Beverages';
      case 'fast foods':
      default:
        return 'Fast Foods';
    }
  }

  Future<void> _showCategoryPicker(String category) async {
    final foods = _canteenFoodsByCategory[category] ?? [];
    if (foods.isEmpty) return;

    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: const Text('Clear selection'),
                onTap: () => Navigator.pop(context, ''),
              ),
              ...foods.map(
                (food) => ListTile(
                  title: Text(food),
                  onTap: () => Navigator.pop(context, food),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (picked == null) return;
    _selectCanteenMenuFood(category, picked.isEmpty ? null : picked);
  }
}
