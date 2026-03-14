import 'package:flutter/material.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  int _page = 0;

  void _next() {
    if (_page < 2) {
      _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final brown = const Color(0xFF7A3F1A);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _buildStyledPage(
                    title: 'Why Healthy Eating Matters',
                    body:
                        'Discover how balanced nutrition fuels your body and mind, giving you the energy to excel in school and life. Small changes make a big difference!',
                    assetImage: 'assets/onboarding/onboarding1.png',
                  ),
                  _buildStyledPage(
                    title: 'Monitor Your Progress',
                    body: 'Set goals, track meals and stay motivated with simple daily check-ins.',
                    assetImage: 'assets/onboarding/onboarding1.png',
                  ),
                  _buildStyledPage(
                    title: 'Learn & Improve',
                    body: 'Access bite-sized lessons and tips to build lifelong healthy habits.',
                    assetImage: 'assets/onboarding/onboarding1.png',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 18.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  3,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    width: _page == i ? 10 : 8,
                    height: _page == i ? 10 : 8,
                    decoration: BoxDecoration(
                      color: _page == i ? brown : Colors.grey.shade300,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _next,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: brown,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                    elevation: 0,
                  ),
                  child: Text(
                    _page < 2 ? 'Next' : 'Get Started',
                    style: const TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStyledPage({required String title, required String body, String? assetImage}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 8),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Pacifico', fontSize: 32)),
          const SizedBox(height: 16),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Poppins', fontSize: 14, color: Colors.black87)),
          const SizedBox(height: 28),
          if (assetImage != null)
            SizedBox(
              height: 260,
              child: Center(child: Image.asset(assetImage, fit: BoxFit.contain)),
            ),
        ],
      ),
    );
  }
}
