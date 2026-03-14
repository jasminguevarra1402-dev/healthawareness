import 'package:flutter/material.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../../data/models/nav_item.dart';
import './home_page.dart';
import '../meals/log_meal_page.dart';
import '../learn/learn_page.dart';
import '../quiz/quiz_page.dart';
import '../progress/progress_page.dart';
import '../student/student_profile_page.dart';
import '../../../core/widgets/app_bottom_nav.dart';

class HomeShell extends StatefulWidget {
  final BottomNavController? controller;
  const HomeShell({super.key, this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final BottomNavController _controller;
  late final PageController _pageController;

  static const List<NavItem> _items = [
    NavItem(
        title: 'Home',
        icon: Icons.home_outlined,
        activeIcon: Icons.home,
        route: '/home'),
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
  ];

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? BottomNavController(items: _items);
    _pageController = PageController(initialPage: _controller.index.value);
    _controller.index.addListener(_onIndexChanged);
  }

  void _onIndexChanged() {
    final p = _controller.index.value;
    if (_pageController.hasClients && _pageController.page?.round() != p) {
      _pageController.animateToPage(
        p,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    _controller.index.removeListener(_onIndexChanged);
    if (widget.controller == null) _controller.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // If not on home tab, go to home tab instead of popping.
        if (_controller.index.value != 0) {
          _controller.setIndex(0);
        } else {
          // Allow pop if on home tab
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: PageView(
          controller: _pageController,
          onPageChanged: (p) => _controller.setIndex(p),
          children: [
            HomePage(bottomNavController: _controller),
            LogMealPage(bottomNavController: _controller),
            LearnPage(bottomNavController: _controller),
            QuizPage(bottomNavController: _controller),
            ProgressPage(bottomNavController: _controller),
            const StudentProfilePage(),
          ],
        ),
        bottomNavigationBar: AppBottomNav(controller: _controller),
      ),
    );
  }
}
