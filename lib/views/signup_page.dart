import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:health_awareness/controllers/auth_controller.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final AuthController _auth = AuthController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  String _role = 'Student';
  String? _grade;
  String? _section;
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
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brown = const Color(0xFF7A3F1A);
    final gradeOrSectionSelected = _grade != null || _section != null;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28.0),
          child: Column(
            children: [
              const SizedBox(height: 36),
              Text(
                'Create an account',
                style: const TextStyle(fontFamily: 'Pacifico', fontSize: 32),
              ),
              const SizedBox(height: 20),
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
                          _obscure ? Icons.visibility_off : Icons.visibility,
                          color: Colors.grey.shade600,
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
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Grade',
                  style: const TextStyle(fontFamily: 'Poppins'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _grade,
                          hint: const Text(
                            'Grade',
                            style: TextStyle(fontFamily: 'Poppins'),
                          ),
                          isExpanded: true,
                          items: ['7', '8', '9', '10']
                              .map(
                                (g) =>
                                    DropdownMenuItem(value: g, child: Text(g)),
                              )
                              .toList(),
                          onChanged: (v) => setState(() {
                            _grade = v;
                            if ((_grade != null || _section != null) &&
                                _role != 'Student') {
                              _role = 'Student';
                            }
                          }),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _section,
                          hint: const Text(
                            'Section',
                            style: TextStyle(fontFamily: 'Poppins'),
                          ),
                          isExpanded: true,
                          items: ['A', 'B', 'C', 'D']
                              .map(
                                (s) =>
                                    DropdownMenuItem(value: s, child: Text(s)),
                              )
                              .toList(),
                          onChanged: (v) => setState(() {
                            _section = v;
                            if ((_grade != null || _section != null) &&
                                _role != 'Student') {
                              _role = 'Student';
                            }
                          }),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _role = 'Student'),
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: _role == 'Student' ? brown : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Center(
                          child: Text(
                            'Student',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w600,
                              color: _role == 'Student'
                                  ? Colors.white
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  Expanded(
                    child: GestureDetector(
                      onTap: gradeOrSectionSelected
                          ? null
                          : () => setState(() => _role = 'Teacher'),
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: _role == 'Teacher'
                              ? brown
                              : (gradeOrSectionSelected
                                    ? Colors.grey.shade200
                                    : Colors.white),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Center(
                          child: Text(
                            'Teacher',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w600,
                              color: _role == 'Teacher'
                                  ? Colors.white
                                  : (gradeOrSectionSelected
                                        ? Colors.grey
                                        : Colors.black87),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: GestureDetector(
                  onTap: gradeOrSectionSelected
                      ? null
                      : () => setState(() => _role = 'Canteen'),
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: _role == 'Canteen'
                          ? brown
                          : (gradeOrSectionSelected
                                ? Colors.grey.shade200
                                : Colors.white),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Center(
                      child: Text(
                        'Canteen',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          color: _role == 'Canteen'
                              ? Colors.white
                              : (gradeOrSectionSelected
                                    ? Colors.grey
                                    : Colors.black87),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (gradeOrSectionSelected)
                const Padding(
                  padding: EdgeInsets.only(top: 8.0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'With grade/section selected, role is limited to Student.',
                      style: TextStyle(fontSize: 12, color: Colors.orange),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: () async {
                    if (_formKey.currentState?.validate() ?? false) {
                      if (_role == 'Student' &&
                          (_grade == null || _section == null)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Student accounts require Grade (7-10) and Section (A-D).',
                            ),
                          ),
                        );
                        return;
                      }

                      await _auth.signup(
                        context,
                        role: _role,
                        grade: _grade,
                        section: _section,
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: brown,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'Sign Up',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    "Don't have an account?",
                    style: TextStyle(fontFamily: 'Poppins'),
                  ),
                  const SizedBox(width: 6.0),
                  GestureDetector(
                    onTap: () =>
                        Navigator.of(context).pushReplacementNamed('/login'),
                    child: Text(
                      'Sign up',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        color: brown,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 36),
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
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextFormField(
        validator: validator,
        controller: controller,
        obscureText: obscure,
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          prefixIcon: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: SvgPicture.asset(
              svgAsset,
              width: 20,
              height: 20,
              colorFilter: ColorFilter.mode(
                Colors.grey.shade700,
                BlendMode.srcIn,
              ),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 48),
          hintText: hint,
          hintStyle: const TextStyle(fontFamily: 'Poppins', color: Colors.grey),
          border: InputBorder.none,
          suffixIcon: suffix,
        ),
      ),
    );
  }
}
