import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';
import '../../controllers/bottom_nav_controller.dart';

class AboutPage extends StatelessWidget {
  final BottomNavController? bottomNavController;

  const AboutPage({super.key, this.bottomNavController});

  Widget _content(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0xFF7A3F1A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: SvgPicture.asset(
                'assets/logo1/logo1.svg',
                width: 40,
                height: 40,
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'NutriTrack HS',
            style: TextStyle(
              fontFamily: 'Pacifico',
              fontSize: 20,
              color: Color(0xFF7A3F1A),
            ),
          ),
          const SizedBox(height: 6),
          const Text('Version 1.0.0', style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 18),
          const Text(
            'About NutriTrack HS',
            style: TextStyle(
              fontFamily: 'Pacifico',
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'NutriTrack HS is a mobile health awareness application designed for high school students to foster healthy eating habits. It provides tools for meal logging, educational content, and progress tracking to prevent future health issues',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 18),
          const Text(
            'Research Team:',
            style: TextStyle(fontFamily: 'Pacifico', fontSize: 16),
          ),
          const SizedBox(height: 8),
          const Text(
            'Biting, Jay-cee Rezan A.\nGuevarra, Jasmin D.\nMariano, Jhonbert Andrei F.\nSalalila, John Lloyd',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF7A3F1A)),
          ),
          const SizedBox(height: 18),
          const Text(
            'Purpose',
            style: TextStyle(fontFamily: 'Pacifico', fontSize: 16),
          ),
          const SizedBox(height: 8),
          const Text(
            'To evaluate the feasibility of a mobile-based awareness app for unhealthy food habits in high school students.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppTopBar(
      title: 'About NutriTrack HS',
      controller: bottomNavController,
      showNotification: false,
    );
    if (bottomNavController != null) {
      return BaseScaffold(
        controller: bottomNavController!,
        appBar: appBar,
        body: _content(context),
        showBottomNav: false,
      );
    }

    return Scaffold(appBar: appBar, body: _content(context));
  }
}
