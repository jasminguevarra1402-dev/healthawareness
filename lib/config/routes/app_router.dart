import 'package:flutter/material.dart';

import '../../presentation/controllers/bottom_nav_controller.dart';
import '../../data/models/article.dart';
import '../../data/models/nav_item.dart';
import '../../presentation/pages/about/about_page.dart';
import '../../presentation/pages/admin/admin_page.dart';
import '../../presentation/pages/learn/article_detail_page.dart';
import '../../presentation/pages/home/home_shell.dart';
import '../../presentation/pages/learn/learn_page.dart';
import '../../presentation/pages/meals/log_meal_page.dart';
import '../../presentation/pages/auth/login_page.dart';
import '../../presentation/pages/meals/meal_approvals_page.dart';
import '../../presentation/pages/notifications/notification_page.dart';
import '../../presentation/pages/onboarding/onboarding_page.dart';
import '../../presentation/pages/progress/progress_page.dart';
import '../../presentation/pages/quiz/quiz_page.dart';
import '../../presentation/pages/auth/signup_page.dart';
import '../../presentation/pages/splash/splash_page.dart';
import '../../presentation/pages/student/student_meal_review_page.dart';
import '../../presentation/pages/student/student_page.dart';
import '../../presentation/pages/student/student_profile_page.dart';
import '../../presentation/pages/teacher/teacher_page.dart';
import '../../presentation/pages/teacher/teacher_send_messages_page.dart';
import './route_names.dart';

/// Centralised route-builder map.
///
/// Pull this map into [MaterialApp.routes] so that [main.dart] stays
/// thin. Each route is defined once here - no scattered literals.
///
/// Data flow:
///   Navigator.pushNamed('/route') → AppRouter.routes['/route'] → Widget
Map<String, WidgetBuilder> buildAppRoutes() {
  return {
    AppRoutes.splash: (_) => const SplashPage(),
    AppRoutes.onboarding: (_) => const OnboardingPage(),
    AppRoutes.login: (_) => const LoginPage(),
    AppRoutes.signup: (_) => const SignupPage(),

    // Student home shell – carries a BottomNavController for the 6-tab layout.
    AppRoutes.home: (_) => HomeShell(
          controller: BottomNavController(
            items: const [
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
            ],
          ),
        ),

    AppRoutes.logMeal: (_) => const LogMealPage(),
    AppRoutes.learn: (_) => const LearnPage(),
    AppRoutes.quiz: (_) => const QuizPage(),
    AppRoutes.progress: (_) => const ProgressPage(),
    AppRoutes.about: (_) => const AboutPage(),
    AppRoutes.notifications: (_) => const NotificationPage(),

    // Article detail receives an [Article] object via route arguments.
    AppRoutes.article: (context) {
      final article =
          ModalRoute.of(context)!.settings.arguments as Article;
      return ArticleDetailPage(article: article);
    },

    AppRoutes.student: (_) => const StudentPage(),
    AppRoutes.studentProfile: (_) => const StudentProfilePage(),

    // Student meal review receives the user-id string via route arguments.
    AppRoutes.studentMealReview: (context) {
      final userId =
          ModalRoute.of(context)?.settings.arguments as String?;
      return StudentMealReviewPage(userId: userId ?? '');
    },

    AppRoutes.teacher: (_) => const TeacherPage(),
    AppRoutes.teacherQuiz: (_) => const TeacherSendMessagesPage(),
    AppRoutes.admin: (_) => const AdminPage(),
    AppRoutes.mealApprovals: (_) => const MealApprovalsPage(),
  };
}
