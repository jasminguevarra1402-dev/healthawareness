import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/user.dart';
import '../database/database_helper.dart';
import 'meal_repository.dart';

enum SignupMode { online, queuedOffline }

class SignupResult {
  final SignupMode mode;

  const SignupResult(this.mode);
}

class AuthRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final DatabaseHelper _dbHelper;
  final MealRepository _mealRepository;

  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? db,
    DatabaseHelper? dbHelper,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = db ?? FirebaseFirestore.instance,
       _dbHelper = dbHelper ?? DatabaseHelper(),
       _mealRepository = MealRepository(dbHelper: dbHelper ?? DatabaseHelper());

  static const String defaultTeacherEmail = 'ian.teacher@heath.local';
  static const String defaultTeacherPassword = 'teacher123';
  static const String defaultCanteenEmail = 'canteen@heath.local';
  static const String defaultCanteenPassword = 'canteen123';

  static const List<String> _teacherReservedEmails = [
    'ian.teacher@heath.local',
    'ian.teacher@health.local',
  ];
  static const List<String> _canteenReservedEmails = [
    'canteen@heath.local',
    'canteen@health.local',
  ];

  // Helper method to hash password (simple hash for demo - in production use proper hashing)
  String _hashPassword(String password) {
    // Simple hash for demo purposes - in production use bcrypt or similar
    return password.hashCode.toString();
  }

  String normalizeRole(String role) {
    final value = role.trim().toLowerCase();
    if (value == 'admin' || value == 'canteen') return 'Canteen';
    if (value == 'teacher') return 'Teacher';
    return 'Student';
  }

  String _fallbackRoleForEmail(String email) {
    final reservedRole = _reservedRoleForEmail(email);
    if (reservedRole != null) return reservedRole;
    return 'Student';
  }

  String _resolveName({
    required String? remoteName,
    required String? cachedName,
    required String email,
  }) {
    final remote = (remoteName ?? '').trim();
    if (remote.isNotEmpty) return remote;

    final cached = (cachedName ?? '').trim();
    if (cached.isNotEmpty) return cached;

    final localPart = email.split('@').first.trim();
    return localPart.isNotEmpty ? localPart : 'Student';
  }

  String? _resolveNullableField({
    required String? remoteValue,
    required String? cachedValue,
  }) {
    final remote = remoteValue?.trim();
    if (remote != null && remote.isNotEmpty) return remote;

    final cached = cachedValue?.trim();
    if (cached != null && cached.isNotEmpty) return cached;

    return null;
  }

  bool _sameNullableText(String? a, String? b) {
    return (a ?? '').trim() == (b ?? '').trim();
  }

  AppUser _mergeUserProfile({
    required String uid,
    required String email,
    required String fallbackRole,
    AppUser? remoteUser,
    AppUser? cachedUser,
  }) {
    final normalizedEmail = email.trim();
    final sourceEmail = (remoteUser?.email ?? '').trim().isNotEmpty
        ? remoteUser!.email.trim()
        : ((cachedUser?.email ?? '').trim().isNotEmpty
              ? cachedUser!.email.trim()
              : normalizedEmail);

    return AppUser(
      uid: uid,
      name: _resolveName(
        remoteName: remoteUser?.name,
        cachedName: cachedUser?.name,
        email: sourceEmail,
      ),
      email: sourceEmail,
      role: normalizeRole(
        (remoteUser?.role ?? '').trim().isNotEmpty
            ? remoteUser!.role
            : ((cachedUser?.role ?? '').trim().isNotEmpty
                  ? cachedUser!.role
                  : fallbackRole),
      ),
      grade: _resolveNullableField(
        remoteValue: remoteUser?.grade,
        cachedValue: cachedUser?.grade,
      ),
      section: _resolveNullableField(
        remoteValue: remoteUser?.section,
        cachedValue: cachedUser?.section,
      ),
    );
  }

  Future<void> _repairUserProfile({
    required AppUser mergedUser,
    AppUser? remoteUser,
    AppUser? cachedUser,
  }) async {
    final needsLocalRepair =
        cachedUser == null ||
        cachedUser.name.trim() != mergedUser.name.trim() ||
        cachedUser.email.trim() != mergedUser.email.trim() ||
        normalizeRole(cachedUser.role) != normalizeRole(mergedUser.role) ||
        !_sameNullableText(cachedUser.grade, mergedUser.grade) ||
        !_sameNullableText(cachedUser.section, mergedUser.section);

    if (needsLocalRepair) {
      await _dbHelper.upsertUserProfile(mergedUser);
    }

    final needsRemoteRepair =
        remoteUser == null ||
        remoteUser.name.trim() != mergedUser.name.trim() ||
        remoteUser.email.trim() != mergedUser.email.trim() ||
        normalizeRole(remoteUser.role) != normalizeRole(mergedUser.role) ||
        !_sameNullableText(remoteUser.grade, mergedUser.grade) ||
        !_sameNullableText(remoteUser.section, mergedUser.section);

    if (needsRemoteRepair && await _isOnline()) {
      await createUserDocument(mergedUser);
    }
  }

  bool roleMatches(String selectedRole, String actualRole) {
    return normalizeRole(selectedRole).toLowerCase() ==
        normalizeRole(actualRole).toLowerCase();
  }

  String? _reservedRoleForEmail(String email) {
    final normalized = email.trim().toLowerCase();
    if (_teacherReservedEmails.contains(normalized)) return 'Teacher';
    if (_canteenReservedEmails.contains(normalized)) return 'Canteen';
    return null;
  }

  void _assertReservedEmailRole(String email, String role) {
    final requiredRole = _reservedRoleForEmail(email);
    if (requiredRole == null) return;

    final normalizedRole = normalizeRole(role);
    if (normalizedRole.toLowerCase() != requiredRole.toLowerCase()) {
      throw FirebaseAuthException(
        code: 'invalid-role-for-email',
        message: '$email is reserved for $requiredRole role only.',
      );
    }
  }

  Future<void> ensureDefaultStaffAccounts() async {
    for (final email in _teacherReservedEmails) {
      await _dbHelper.removeUsersByEmailWithDifferentRole(email, 'Teacher');
      final teacher = await _dbHelper.getUserByEmail(email);
      if (teacher == null) {
        await _dbHelper.saveUser(
          AppUser(
            uid: 'seed_teacher_${email.hashCode.abs()}',
            name: 'Ian',
            email: email,
            role: 'Teacher',
          ),
          _hashPassword(defaultTeacherPassword),
        );
      }
    }

    for (final email in _canteenReservedEmails) {
      await _dbHelper.removeUsersByEmailWithDifferentRole(email, 'Canteen');
      final canteen = await _dbHelper.getUserByEmail(email);
      if (canteen == null) {
        await _dbHelper.saveUser(
          AppUser(
            uid: 'seed_canteen_${email.hashCode.abs()}',
            name: 'Canteen',
            email: email,
            role: 'Canteen',
          ),
          _hashPassword(defaultCanteenPassword),
        );
      }
    }
  }

  Future<bool> _isOnline() async {
    final connectivity = await Connectivity().checkConnectivity();
    return connectivity.any((result) => result != ConnectivityResult.none);
  }

  Future<void> syncUsersBidirectional({String? preferredUid}) async {
    if (!await _isOnline()) return;

    try {
      final remoteSnapshot = await _db.collection('users').get();
      final remoteUids = <String>{};

      for (final doc in remoteSnapshot.docs) {
        final map = doc.data();
        final remoteUser = AppUser.fromMap(doc.id, map);
        final localByUid = await _dbHelper.getUser(remoteUser.uid);
        final localByEmail = remoteUser.email.trim().isEmpty
            ? null
            : await _dbHelper.getUserByEmail(remoteUser.email.trim());
        final normalizedUser = _mergeUserProfile(
          uid: remoteUser.uid,
          email: remoteUser.email,
          fallbackRole: remoteUser.role,
          remoteUser: remoteUser,
          cachedUser: localByUid ?? localByEmail,
        );

        remoteUids.add(normalizedUser.uid);
        await _repairUserProfile(
          mergedUser: normalizedUser,
          remoteUser: remoteUser,
          cachedUser: localByUid ?? localByEmail,
        );
      }

      final localRows = await _dbHelper.getAllUserRows();
      for (final row in localRows) {
        final uid = (row['uid'] as String?) ?? '';
        if (uid.isEmpty || remoteUids.contains(uid)) continue;

        final isPendingSync = (row['isPendingSync'] as int? ?? 0) == 1;
        if (isPendingSync || uid.startsWith('seed_')) continue;

        final localUser = AppUser(
          uid: uid,
          name: (row['name'] as String?) ?? '',
          email: (row['email'] as String?) ?? '',
          role: normalizeRole((row['role'] as String?) ?? 'Student'),
          grade: row['grade'] as String?,
          section: row['section'] as String?,
        );

        if (localUser.email.isEmpty) continue;
        await _repairUserProfile(mergedUser: localUser, cachedUser: localUser);
      }
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;

      final uid = preferredUid ?? _auth.currentUser?.uid;
      if (uid == null || uid.isEmpty) return;

      try {
        final remoteUser = await fetchUser(uid);
        if (remoteUser != null) {
          await _dbHelper.upsertUserProfile(
            AppUser(
              uid: remoteUser.uid,
              name: remoteUser.name,
              email: remoteUser.email.trim(),
              role: normalizeRole(remoteUser.role),
              grade: remoteUser.grade,
              section: remoteUser.section,
            ),
          );
        }
      } on FirebaseException catch (inner) {
        if (inner.code != 'permission-denied') rethrow;
      }
    }
  }

  Future<SignupResult> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
    String? grade,
    String? section,
  }) async {
    final passwordHash = _hashPassword(password);
    final normalizedEmail = email.trim();
    final normalizedRole = normalizeRole(role);

    _assertReservedEmailRole(normalizedEmail, normalizedRole);

    if (!await _isOnline()) {
      throw FirebaseAuthException(
        code: 'network-request-failed',
        message: 'Signup requires an internet connection.',
      );
    }

    final credential = await _auth.createUserWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    final uid = credential.user?.uid;
    if (uid != null) {
      final user = AppUser(
        uid: uid,
        name: name,
        email: normalizedEmail,
        role: normalizedRole,
        grade: grade,
        section: section,
      );
      await createUserDocument(user);
      await _dbHelper.saveUser(user, passwordHash);
      await _dbHelper.setActiveUser(uid);
      await syncUsersBidirectional(preferredUid: uid);
    }

    await syncPendingStudentSignups();
    return const SignupResult(SignupMode.online);
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    await ensureDefaultStaffAccounts();
    final normalizedEmail = email.trim();
    final passwordHash = _hashPassword(password);

    Future<UserCredential> tryOfflineLogin() async {
      final cachedUser = await _dbHelper.getUserByCredentials(
        normalizedEmail,
        passwordHash,
      );
      if (cachedUser != null) {
        await _dbHelper.setActiveUser(cachedUser.uid);
        throw FirebaseAuthException(
          code: 'offline_login',
          message: 'Offline login successful',
        );
      }

      throw FirebaseAuthException(
        code: 'network-request-failed',
        message:
            'No internet connection and no cached account found for this user.',
      );
    }

    if (!await _isOnline()) {
      return tryOfflineLogin();
    }

    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      if (credential.user != null) {
        final cachedByUid = await _dbHelper.getUser(credential.user!.uid);
        final cachedByEmail = await _dbHelper.getUserByEmail(normalizedEmail);
        final cachedUser = cachedByUid ?? cachedByEmail;

        AppUser? user;
        try {
          user = await fetchUser(credential.user!.uid);
        } catch (_) {
          user = null;
        }

        user = _mergeUserProfile(
          uid: credential.user!.uid,
          email: normalizedEmail,
          fallbackRole: _fallbackRoleForEmail(normalizedEmail),
          remoteUser: user,
          cachedUser: cachedUser,
        );

        if (user.uid != credential.user!.uid) {
          user = AppUser(
            uid: credential.user!.uid,
            name: user.name,
            email: user.email,
            role: normalizeRole(user.role),
            grade: user.grade,
            section: user.section,
          );
        }

        _assertReservedEmailRole(normalizedEmail, user.role);

        await _dbHelper.saveUser(user, passwordHash);
        await _repairUserProfile(
          mergedUser: user,
          remoteUser: await fetchUser(credential.user!.uid),
          cachedUser: cachedUser,
        );
        await _dbHelper.setActiveUser(user.uid);
        await syncUsersBidirectional(preferredUid: user.uid);
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'network-request-failed') {
        return tryOfflineLogin();
      }
      rethrow;
    } catch (e) {
      if (!await _isOnline()) {
        return tryOfflineLogin();
      }
      rethrow;
    }
  }

  Future<void> syncOfflineDataForUser(AppUser? user) async {
    if (user == null) return;
    if (!await _isOnline()) return;

    await syncUsersBidirectional(preferredUid: user.uid);
    await syncPendingStudentSignups();
    await _syncEngagementData(user.uid);

    final role = normalizeRole(user.role).toLowerCase();
    if (role == 'canteen') {
      await _mealRepository.syncMeals('canteen');
      return;
    }

    await _mealRepository.syncMeals(user.uid);
  }

  String _safeDocId(String input) {
    return input
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
  }

  Future<void> _syncEngagementData(String userId) async {
    await _syncUserActivityRecords(userId);
    await _syncQuizScoreRecords(userId);
    await _syncArticleReadRecords(userId);
  }

  Future<void> _syncUserActivityRecords(String userId) async {
    final localActivities = await _dbHelper.getUserActivities(userId);
    final localKeys = <String>{
      for (final row in localActivities)
        '${row['activity_type'] ?? ''}|${row['points'] ?? 0}|${row['timestamp'] ?? ''}',
    };

    final col = _db.collection('users').doc(userId).collection('user_activity');

    for (final row in localActivities) {
      final ts = (row['timestamp'] as String?) ?? '';
      final type = (row['activity_type'] as String?) ?? '';
      final points = (row['points'] as num?)?.toInt() ?? 0;
      final date = (row['date'] as String?) ?? '';
      final docId = _safeDocId('${ts}_${type}_$points');

      await col.doc(docId).set({
        'userId': userId,
        'activity_type': type,
        'points': points,
        'timestamp': ts,
        'date': date,
      }, SetOptions(merge: true));
    }

    final remote = await col.get();
    for (final doc in remote.docs) {
      final data = doc.data();
      final key =
          '${data['activity_type'] ?? ''}|${data['points'] ?? 0}|${data['timestamp'] ?? ''}';
      if (localKeys.contains(key)) continue;

      await _dbHelper.insertUserActivityRecord(
        userId: (data['userId'] as String?) ?? userId,
        activityType: (data['activity_type'] as String?) ?? 'activity',
        points: (data['points'] as num?)?.toInt() ?? 0,
        timestamp:
            (data['timestamp'] as String?) ?? DateTime.now().toIso8601String(),
        date:
            (data['date'] as String?) ??
            DateTime.now().toIso8601String().split('T')[0],
      );
    }
  }

  Future<void> _syncQuizScoreRecords(String userId) async {
    final localScores = await _dbHelper.getUserQuizScores(userId);
    final localKeys = <String>{
      for (final row in localScores)
        '${row['score'] ?? 0}|${row['totalQuestions'] ?? 0}|${row['timestamp'] ?? ''}',
    };

    final col = _db.collection('users').doc(userId).collection('quiz_scores');

    for (final row in localScores) {
      final ts = (row['timestamp'] as String?) ?? '';
      final score = (row['score'] as num?)?.toInt() ?? 0;
      final totalQuestions = (row['totalQuestions'] as num?)?.toInt() ?? 0;
      final percentage = (row['percentage'] as num?)?.toDouble() ?? 0.0;
      final date = (row['date'] as String?) ?? '';
      final docId = _safeDocId('${ts}_${score}_$totalQuestions');

      await col.doc(docId).set({
        'userId': userId,
        'score': score,
        'totalQuestions': totalQuestions,
        'percentage': percentage,
        'timestamp': ts,
        'date': date,
      }, SetOptions(merge: true));
    }

    final remote = await col.get();
    for (final doc in remote.docs) {
      final data = doc.data();
      final key =
          '${data['score'] ?? 0}|${data['totalQuestions'] ?? 0}|${data['timestamp'] ?? ''}';
      if (localKeys.contains(key)) continue;

      await _dbHelper.insertQuizScoreRecord(
        userId: (data['userId'] as String?) ?? userId,
        score: (data['score'] as num?)?.toInt() ?? 0,
        totalQuestions: (data['totalQuestions'] as num?)?.toInt() ?? 1,
        percentage: (data['percentage'] as num?)?.toDouble() ?? 0.0,
        timestamp:
            (data['timestamp'] as String?) ?? DateTime.now().toIso8601String(),
        date:
            (data['date'] as String?) ??
            DateTime.now().toIso8601String().split('T')[0],
      );
    }
  }

  Future<void> _syncArticleReadRecords(String userId) async {
    final localReads = await _dbHelper.getUserArticleReads(userId);
    final localKeys = <String>{
      for (final row in localReads)
        '${row['articleId'] ?? ''}|${row['date'] ?? ''}',
    };

    final col = _db.collection('users').doc(userId).collection('article_reads');

    for (final row in localReads) {
      final articleId = (row['articleId'] as String?) ?? '';
      final timestamp = (row['timestamp'] as String?) ?? '';
      final date = (row['date'] as String?) ?? '';
      final docId = _safeDocId('${articleId}_$date');

      await col.doc(docId).set({
        'userId': userId,
        'articleId': articleId,
        'timestamp': timestamp,
        'date': date,
      }, SetOptions(merge: true));
    }

    final remote = await col.get();
    for (final doc in remote.docs) {
      final data = doc.data();
      final key = '${data['articleId'] ?? ''}|${data['date'] ?? ''}';
      if (localKeys.contains(key)) continue;

      await _dbHelper.insertArticleReadRecord(
        userId: (data['userId'] as String?) ?? userId,
        articleId: (data['articleId'] as String?) ?? '',
        timestamp:
            (data['timestamp'] as String?) ?? DateTime.now().toIso8601String(),
        date:
            (data['date'] as String?) ??
            DateTime.now().toIso8601String().split('T')[0],
      );
    }
  }

  /// Saves a student's profile to both local SQLite and Firestore (if online).
  /// Use this whenever editing a user profile from any dashboard so that the
  /// data is always in sync regardless of which device is reading.
  Future<void> updateStudentProfile(AppUser user) async {
    await _dbHelper.upsertUserProfile(user);
    if (await _isOnline()) {
      try {
        await createUserDocument(user);
      } catch (_) {
        // Silently ignore — local update is committed; remote will repair on
        // the next successful getCurrentUser() cycle.
      }
    }
  }

  Future<void> createUserDocument(AppUser user) async {
    await _db.collection('users').doc(user.uid).set(user.toMap());

    // Update cached user with additional data
    // We need to preserve the password hash - this is a limitation
    // For now, just update the user data
  }

  Future<AppUser?> fetchUser(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    if (!snap.exists) return null;
    return AppUser.fromMap(uid, snap.data()!);
  }

  // Get cached user from SQLite (for offline login)
  Future<AppUser?> getCachedUser() async {
    return await _dbHelper.getLoggedInUser();
  }

  // Check if user is logged in (cached)
  Future<bool> isUserLoggedIn() async {
    return await _dbHelper.isUserLoggedIn();
  }

  // Get current user (from Firebase or cache)
  Future<AppUser?> getCurrentUser() async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser != null) {
      final loginEmail = (firebaseUser.email ?? '').trim();
      final cachedByUid = await _dbHelper.getUser(firebaseUser.uid);
      final cachedByEmail = loginEmail.isEmpty
          ? null
          : await _dbHelper.getUserByEmail(loginEmail);
      final cachedUser = cachedByUid ?? cachedByEmail;

      AppUser? remoteUser;
      try {
        remoteUser = await fetchUser(firebaseUser.uid);
      } catch (_) {
        remoteUser = null;
      }

      final mergedUser = _mergeUserProfile(
        uid: firebaseUser.uid,
        email: loginEmail,
        fallbackRole: _fallbackRoleForEmail(loginEmail),
        remoteUser: remoteUser,
        cachedUser: cachedUser,
      );
      _assertReservedEmailRole(mergedUser.email, mergedUser.role);
      await _repairUserProfile(
        mergedUser: mergedUser,
        remoteUser: remoteUser,
        cachedUser: cachedUser,
      );
      return mergedUser;
    }
    // If no Firebase user, get from cache
    return await _dbHelper.getLoggedInUser();
  }

  // Clear cache on logout
  Future<void> clearCache() async {
    await _dbHelper.clearAllUsers();
  }

  // Delete specific user cache
  Future<void> deleteUserCache(String uid) async {
    await _dbHelper.deleteUser(uid);
  }

  // Sign out from Firebase and clear cache
  Future<void> signOut() async {
    await _auth.signOut();
    await _dbHelper.clearActiveUser();
  }

  Future<int> syncPendingStudentSignups() async {
    if (!await _isOnline()) return 0;

    final pendingSignups = await _dbHelper.getPendingStudentSignups();
    if (pendingSignups.isEmpty) return 0;

    var syncedCount = 0;
    for (final pending in pendingSignups) {
      final pendingUid = pending['uid'] as String?;
      final email = pending['email'] as String?;
      final plainPassword = pending['plain_password'] as String?;

      if (pendingUid == null || email == null || plainPassword == null) {
        continue;
      }

      try {
        final credential = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: plainPassword,
        );

        final firebaseUid = credential.user?.uid;
        if (firebaseUid == null) continue;

        final syncedUser = AppUser(
          uid: firebaseUid,
          name: (pending['name'] as String?) ?? '',
          email: email,
          role: (pending['role'] as String?) ?? 'Student',
          grade: pending['grade'] as String?,
          section: pending['section'] as String?,
        );

        await createUserDocument(syncedUser);
        await _dbHelper.deleteUser(pendingUid);
        await _dbHelper.saveUser(syncedUser, _hashPassword(plainPassword));
        syncedCount++;
      } on FirebaseAuthException {
        continue;
      } catch (_) {
        continue;
      }
    }

    return syncedCount;
  }
}
