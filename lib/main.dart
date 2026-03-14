import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';

import './config/routes/app_router.dart';
import './core/themes/app_theme.dart';
import './presentation/controllers/auth_controller.dart';
import './presentation/controllers/points_controller.dart';
import 'firebase_options.dart';
import './presentation/pages/splash/splash_page.dart';

/// App entry point.
///
/// Responsibilities here are intentionally minimal:
///  1. Bootstrap Firebase.
///  2. Provide global [ChangeNotifier]s via [MultiProvider].
///  3. Hand off route definitions to [buildAppRoutes] (see app/app_routes.dart).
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
        theme: AppTheme.light(),
        home: const SplashPage(),
        routes: buildAppRoutes(),
      ),
    );
  }
}
