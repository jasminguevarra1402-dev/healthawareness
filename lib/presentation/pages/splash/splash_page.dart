import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  double _progress = 0.0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkCachedUserAndProceed();
  }

  Future<void> _checkCachedUserAndProceed() async {
    // Always go to onboarding first
    const totalTicks = 24;
    int tick = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      tick++;
      if (!mounted) return;
      setState(() {
        _progress = (tick / totalTicks).clamp(0.0, 1.0);
      });
      if (tick >= totalTicks) {
        _timer?.cancel();
        if (!mounted) return;
        // Always navigate to onboarding first
        Navigator.of(context).pushReplacementNamed('/onboarding');
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFB6FFD0), Color(0xFFE6FFE9)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFF7A3F1A),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          'assets/logo1/logo1.svg',
                          width: 32,
                          height: 32,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Eat Smart, Live Heart-healthy',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 3),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 12.0,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final widthFactor = constraints.maxWidth > 600 ? 0.5 : 0.9;
                    return Align(
                      alignment: Alignment.center,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: FractionallySizedBox(
                          widthFactor: widthFactor,
                          child: LinearProgressIndicator(
                            value: _progress,
                            minHeight: 8,
                            backgroundColor: const Color.fromRGBO(
                              255,
                              255,
                              255,
                              0.9,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              const Color(0xFF7A3F1A),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
