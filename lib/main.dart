import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';

// 🔽 ADDED: splash page import
import 'views/splash_page.dart';

import 'views/onboarding_page.dart';
import 'views/login_page.dart';
import 'views/signup_page.dart';
import 'views/about_page.dart';
import 'views/notification_page.dart';
import 'views/home_shell.dart';
import 'views/log_meal_page.dart';
import 'views/learn_page.dart';
import 'views/quiz_page.dart';
import 'views/progress_page.dart';
import 'views/student_page.dart';
import 'views/student_profile_page.dart';
import 'views/student_meal_review_page.dart';
import 'views/teacher_page.dart';
import 'views/teacher_send_messages_page.dart';
import 'views/admin_page.dart';
import 'views/meal_approvals_page.dart';
import 'models/article.dart';
import 'views/article_detail_page.dart';
import 'bottom_nav.dart';
import 'controllers/auth_controller.dart';
import 'controllers/points_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthController()),
        ChangeNotifierProvider(create: (_) => PointsController()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Health Awareness',
        theme: ThemeData(
          fontFamily: 'Poppins',
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFFFFFF)),
        ),

        // 🔽 CHANGED: app now starts at SplashPage
        home: const SplashPage(),

        routes: {
          // 🔽 ADDED splash route (recommended)
          '/splash': (context) => const SplashPage(),

          '/onboarding': (context) => const OnboardingPage(),
          '/login': (context) => const LoginPage(),
          '/signup': (context) => const SignupPage(),
          '/home': (context) => HomeShell(
            controller: BottomNavController(
              items: const [
                NavItem(title: 'Home', icon: Icons.home, route: '/home'),
                NavItem(
                  title: 'Log Meal',
                  icon: Icons.restaurant,
                  route: '/log_meal',
                ),
                NavItem(title: 'Learn', icon: Icons.menu_book, route: '/learn'),
                NavItem(title: 'Quiz', icon: Icons.quiz, route: '/quiz'),
                NavItem(
                  title: 'Progress',
                  icon: Icons.trending_up,
                  route: '/progress',
                ),
              ],
            ),
          ),
          '/log_meal': (context) => const LogMealPage(),
          '/learn': (context) => const LearnPage(),
          '/quiz': (context) => const QuizPage(),
          '/progress': (context) => const ProgressPage(),
          '/about': (context) => const AboutPage(),
          '/notifications': (context) => const NotificationPage(),
          '/article': (context) {
            final article =
                ModalRoute.of(context)!.settings.arguments as Article;
            return ArticleDetailPage(article: article);
          },
          '/student': (context) => const StudentPage(),
          '/student_profile': (context) => const StudentProfilePage(),
          '/student_meal_review': (context) {
            final userId =
                ModalRoute.of(context)?.settings.arguments as String?;
            return StudentMealReviewPage(userId: userId ?? '');
          },
          '/teacher': (context) => const TeacherPage(),
          '/teacher_quiz': (context) => const TeacherSendMessagesPage(),
          '/admin': (context) => const AdminPage(),
          '/meal_approvals': (context) => const MealApprovalsPage(),
        },
      ),
    );
  }
}
