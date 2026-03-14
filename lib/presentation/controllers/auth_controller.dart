import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../../data/models/user.dart';
import '../../data/repositories/auth_repository.dart';

class AuthController extends ChangeNotifier {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmController = TextEditingController();

  final AuthRepository repo;
  StreamSubscription<dynamic>? _connectivitySubscription;

  AuthController({AuthRepository? repository})
    : repo = repository ?? AuthRepository() {
    _startAutoSyncOnReconnect();
  }

  void _startAutoSyncOnReconnect() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      result,
    ) async {
      final hasConnection = result.any(
        (item) => item != ConnectivityResult.none,
      );
      if (!hasConnection) {
        return;
      }

      try {
        final user = await repo.getCurrentUser();
        await repo.syncOfflineDataForUser(user);
      } catch (_) {
        // Best effort background sync.
      }
    });
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  Future<void> logout(BuildContext context) async {
    try {
      // Sign out from Firebase and clear cached user from SQLite
      await repo.signOut();

      emailController.clear();
      passwordController.clear();

      if (!context.mounted) return;

      // Navigate to login page
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil('/login', (Route<dynamic> route) => false);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Logout failed: ${e.toString()}')));
    }
  }

  String? validateEmail(String? v) {
    final value = v ?? '';
    if (value.isEmpty) return 'Email is required';
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(value)) return 'Enter a valid email';
    return null;
  }

  String? validatePassword(String? v) {
    final value = v ?? '';
    if (value.isEmpty) return 'Password is required';
    if (value.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  bool _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    return false;
  }

  Future<bool> login(BuildContext context, {String? selectedRole}) async {
    final emailErr = validateEmail(emailController.text);
    if (emailErr != null) return _showError(context, emailErr);
    final passErr = validatePassword(passwordController.text);
    if (passErr != null) return _showError(context, passErr);

    try {
      await repo.ensureDefaultStaffAccounts();

      await repo.signIn(
        email: emailController.text.trim(),
        password: passwordController.text,
      );

      final currentUser = await repo.getCurrentUser();
      await repo.syncOfflineDataForUser(currentUser);
      final actualRole = currentUser?.role ?? 'Student';

      if (selectedRole != null && !repo.roleMatches(selectedRole, actualRole)) {
        if (context.mounted) {
          return _showError(
            context,
            'Selected role does not match this account. Please choose ${repo.normalizeRole(actualRole)}.',
          );
        }
        return false;
      }

      final roleToUse = selectedRole ?? actualRole;
      if (context.mounted) {
        _redirectBasedOnRole(context, roleToUse);
      }
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'offline_login') {
        final currentUser = await repo.getCurrentUser();
        await repo.syncOfflineDataForUser(currentUser);
        final actualRole = currentUser?.role ?? 'Student';

        if (selectedRole != null &&
            !repo.roleMatches(selectedRole, actualRole)) {
          if (context.mounted) {
            return _showError(
              context,
              'Selected role does not match this account. Please choose ${repo.normalizeRole(actualRole)}.',
            );
          }
          return false;
        }

        final roleToUse = selectedRole ?? actualRole;
        if (context.mounted) {
          _redirectBasedOnRole(context, roleToUse);
        }
        return true;
      }
      if (context.mounted) {
        final message = (e.message != null && e.message!.trim().isNotEmpty)
            ? e.message!
            : 'Authentication failed. Please try again.';
        return _showError(context, message);
      }
      return false;
    } catch (e) {
      if (context.mounted) {
        return _showError(
          context,
          e is Exception ? e.toString() : 'Authentication failed',
        );
      }
      return false;
    }
  }

  void _redirectBasedOnRole(BuildContext context, String role) {
    if (!context.mounted) return;

    switch (role.toLowerCase()) {
      case 'admin':
      case 'canteen':
        Navigator.of(context).pushReplacementNamed('/admin');
        break;
      case 'teacher':
        Navigator.of(context).pushReplacementNamed('/teacher');
        break;
      case 'student':
      default:
        Navigator.of(context).pushReplacementNamed('/student');
        break;
    }
  }

  Future<bool> signup(
    BuildContext context, {
    required String role,
    String? grade,
    String? section,
  }) async {
    if (role.toLowerCase() == 'student') {
      return _showError(
        context,
        'Student signup is disabled. Ask your teacher for your login credentials.',
      );
    }

    final name = nameController.text.trim();
    if (name.isEmpty) return _showError(context, 'Name is required');
    final emailErr = validateEmail(emailController.text);
    if (emailErr != null) return _showError(context, emailErr);
    final passErr = validatePassword(passwordController.text);
    if (passErr != null) return _showError(context, passErr);
    if (passwordController.text != confirmController.text) {
      return _showError(context, 'Passwords do not match');
    }

    try {
      final result = await repo.signUp(
        name: name,
        email: emailController.text.trim(),
        password: passwordController.text,
        role: role,
        grade: grade,
        section: section,
      );

      if (!context.mounted) return false;

      final message = result.mode == SignupMode.online
          ? 'Signup successful! You can now log in.'
          : 'Signup successful! You can now log in.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));

      Navigator.of(context).pushReplacementNamed('/login');
      return true;
    } catch (e) {
      if (context.mounted) {
        return _showError(
          context,
          e is Exception ? e.toString() : 'Registration failed',
        );
      }
      return false;
    }
  }

  Future<int> syncPendingStudents() async {
    return await repo.syncPendingStudentSignups();
  }

  /// Create a student account from the teacher dashboard.
  /// Uses a secondary Firebase app so the teacher's session is preserved.
  Future<void> createStudentAccount({
    required String name,
    required String email,
    required String password,
    String? grade,
    String? section,
  }) {
    return repo.createStudentAccount(
      name: name,
      email: email,
      password: password,
      grade: grade,
      section: section,
    );
  }

  /// Update a student (or any user) profile in both SQLite and Firestore.
  Future<void> updateStudentProfile(AppUser user) =>
      repo.updateStudentProfile(user);

  Future<AppUser?> get currentUser async {
    final user = await repo.getCurrentUser();
    await repo.syncOfflineDataForUser(user);
    return await repo.getCurrentUser();
  }
}
