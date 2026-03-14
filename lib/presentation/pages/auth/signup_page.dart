import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../controllers/auth_controller.dart';
import '../../../core/constants/app_colors.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final AuthController _auth = AuthController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _teacherCodeController = TextEditingController();
  bool _obscureCode = true;
  bool _obscure = true;
  StreamSubscription<dynamic>? _connectivitySubscription;

  @override
  void initState() {
    super.initState();
    _startConnectivitySync();
  }

  void _startConnectivitySync() {
    _auth.syncPendingStudents();
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      result,
    ) {
      if (result.any((item) => item != ConnectivityResult.none)) {
        _auth.syncPendingStudents();
      }
    });
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _teacherCodeController.dispose();
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),

              // ── Branding ──────────────────────────────────────────────────
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.softTeal,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [
                          BoxShadow(
                            blurRadius: 10,
                            color: AppColors.cardShadow,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.person_add_outlined,
                        size: 30,
                        color: AppColors.darkPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Create an Account',
                      style: TextStyle(
                        fontFamily: 'Pacifico',
                        fontSize: 26,
                        color: AppColors.darkPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Join NutriTrack HS today',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // ── Form fields ───────────────────────────────────────────────
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    _buildInput(
                      hint: 'Enter your full name',
                      svgAsset: 'assets/icons/Letter.svg',
                      controller: _auth.nameController,
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Name is required' : null,
                    ),
                    const SizedBox(height: 12),
                    _buildInput(
                      hint: 'your.email@example.com',
                      svgAsset: 'assets/icons/Letter.svg',
                      controller: _auth.emailController,
                      validator: _auth.validateEmail,
                    ),
                    const SizedBox(height: 12),
                    _buildInput(
                      hint: 'Create your password',
                      svgAsset: 'assets/icons/Secure.svg',
                      controller: _auth.passwordController,
                      obscure: _obscure,
                      validator: _auth.validatePassword,
                      suffix: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.muted,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInput(
                      hint: 'Re-enter your password',
                      svgAsset: 'assets/icons/Secure.svg',
                      controller: _auth.confirmController,
                      obscure: _obscure,
                      validator: (v) => v == _auth.passwordController.text
                          ? null
                          : 'Passwords do not match',
                    ),
                    const SizedBox(height: 12),
                    _buildInput(
                      hint: 'Enter teacher code',
                      svgAsset: 'assets/icons/Secure.svg',
                      controller: _teacherCodeController,
                      obscure: _obscureCode,
                      validator: (v) => (v?.trim() ?? '') == 'teacher123'
                          ? null
                          : 'Invalid teacher code',
                      suffix: IconButton(
                        onPressed: () =>
                            setState(() => _obscureCode = !_obscureCode),
                        icon: Icon(
                          _obscureCode
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.muted,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // ── Sign up button ────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: () async {
                    if (_formKey.currentState?.validate() ?? false) {
                      await _auth.signup(
                        context,
                        role: 'Teacher',
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.darkPrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                    textStyle: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Create Account'),
                ),
              ),

              const SizedBox(height: 20),

              // ── Login link ────────────────────────────────────────────────
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "Don't have an account?",
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => Navigator.of(context)
                          .pushReplacementNamed('/login'),
                      child: const Text(
                        'Log in',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkPrimary,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.darkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInput({
    required String hint,
    required String svgAsset,
    TextEditingController? controller,
    bool obscure = false,
    Widget? suffix,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: TextFormField(
        validator: validator,
        controller: controller,
        obscureText: obscure,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          color: AppColors.darkPrimary,
        ),
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          prefixIcon: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: SvgPicture.asset(
              svgAsset,
              width: 20,
              height: 20,
              colorFilter: const ColorFilter.mode(
                AppColors.muted,
                BlendMode.srcIn,
              ),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 48),
          hintText: hint,
          hintStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: AppColors.muted,
          ),
          border: InputBorder.none,
          errorBorder: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          suffixIcon: suffix,
        ),
      ),
    );
  }

}
