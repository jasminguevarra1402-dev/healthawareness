import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../../models/user.dart';
import '../../models/article.dart';
import '../../models/meal.dart';
import '../../models/pending_approval.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'n ');

    return await openDatabase(
      path,
      version: 15,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
        CREATE TABLE users(
          uid TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          email TEXT NOT NULL,
          role TEXT NOT NULL,
          grade TEXT,
          section TEXT,
          password_hash TEXT NOT NULL,
          isPendingSync INTEGER NOT NULL DEFAULT 0,
          plain_password TEXT
        )
      ''');

    await db.execute('''
        CREATE TABLE articles(
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          description TEXT NOT NULL,
          content TEXT NOT NULL,
          iconName TEXT NOT NULL,
          iconColor TEXT NOT NULL,
          order_index INTEGER NOT NULL,
          isSynced INTEGER NOT NULL DEFAULT 0
        )
      ''');

    await db.execute('''
        CREATE TABLE meals(
          id TEXT PRIMARY KEY,
          userId TEXT NOT NULL,
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          calories INTEGER NOT NULL,
          timestamp TEXT NOT NULL,
          photo_path TEXT,
          isSynced INTEGER NOT NULL DEFAULT 0
        )
      ''');

    await db.execute('''
        CREATE TABLE user_activity(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          userId TEXT NOT NULL,
          activity_type TEXT NOT NULL,
          points INTEGER NOT NULL,
          timestamp TEXT NOT NULL,
          date TEXT NOT NULL
        )
      ''');

    await db.execute('''
        CREATE TABLE quiz_scores(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          userId TEXT NOT NULL,
          score INTEGER NOT NULL,
          totalQuestions INTEGER NOT NULL,
          percentage REAL NOT NULL,
          timestamp TEXT NOT NULL,
          date TEXT NOT NULL
        )
      ''');

    await db.execute('''
        CREATE TABLE quiz_attempt_answers(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          quiz_score_id INTEGER NOT NULL,
          userId TEXT NOT NULL,
          question_index INTEGER NOT NULL,
          question_text TEXT NOT NULL,
          selected_answer TEXT,
          correct_answer TEXT NOT NULL,
          is_correct INTEGER NOT NULL,
          timestamp TEXT NOT NULL
        )
      ''');

    await db.execute('''
        CREATE TABLE article_reads(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          userId TEXT NOT NULL,
          articleId TEXT NOT NULL,
          timestamp TEXT NOT NULL,
          date TEXT NOT NULL,
          UNIQUE(userId, articleId, date)
        )
      ''');

    await db.execute('''
        CREATE TABLE pending_approvals(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id TEXT NOT NULL,
          food_name TEXT NOT NULL,
          meal_type TEXT NOT NULL,
          calories INTEGER NOT NULL,
          health_classification TEXT NOT NULL,
          photo_path TEXT,
          submitted_at TEXT NOT NULL,
          reviewed_at TEXT,
          status TEXT NOT NULL DEFAULT 'pending'
        )
      ''');

    await db.execute('''
        CREATE TABLE teacher_posts(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          teacher_name TEXT NOT NULL,
          type TEXT NOT NULL,
          target_type TEXT NOT NULL,
          target_value TEXT,
          message TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');

    await db.execute('''
        CREATE TABLE notification_reads(
          user_id TEXT NOT NULL,
          post_id INTEGER NOT NULL,
          seen_at TEXT NOT NULL,
          PRIMARY KEY(user_id, post_id)
        )
      ''');

    await db.execute('''
        CREATE TABLE session_state(
          key TEXT PRIMARY KEY,
          value TEXT
        )
      ''');

    await db.execute('''
        CREATE TABLE quiz_completions(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          userId TEXT NOT NULL,
          quizId TEXT NOT NULL,
          score INTEGER NOT NULL,
          totalQuestions INTEGER NOT NULL,
          completedAt TEXT NOT NULL,
          UNIQUE(userId, quizId)
        )
      ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
          CREATE TABLE articles(
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            description TEXT NOT NULL,
            content TEXT NOT NULL,
            iconName TEXT NOT NULL,
            iconColor TEXT NOT NULL,
            order_index INTEGER NOT NULL,
            isSynced INTEGER NOT NULL DEFAULT 0
          )
        ''');
    }
    if (oldVersion < 3) {
      await db.execute('''
          CREATE TABLE meals(
            id TEXT PRIMARY KEY,
            userId TEXT NOT NULL,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            calories INTEGER NOT NULL,
            timestamp TEXT NOT NULL,
            photo_path TEXT,
            isSynced INTEGER NOT NULL DEFAULT 0
          )
        ''');
    }
    if (oldVersion < 4) {
      await db.execute('''
          CREATE TABLE user_activity(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL,
            activity_type TEXT NOT NULL,
            points INTEGER NOT NULL,
            timestamp TEXT NOT NULL,
            date TEXT NOT NULL
          )
        ''');
    }
    if (oldVersion < 5) {
      await db.execute('''
          CREATE TABLE quiz_scores(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL,
            score INTEGER NOT NULL,
            totalQuestions INTEGER NOT NULL,
            percentage REAL NOT NULL,
            timestamp TEXT NOT NULL,
            date TEXT NOT NULL
          )
        ''');
    }
    if (oldVersion < 6) {
      await db.execute('''
          CREATE TABLE article_reads(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL,
            articleId TEXT NOT NULL,
            timestamp TEXT NOT NULL,
            date TEXT NOT NULL,
            UNIQUE(userId, articleId, date)
          )
        ''');
    }
    if (oldVersion < 7) {
      await db.execute('''
          CREATE TABLE pending_approvals(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL,
            mealName TEXT NOT NULL,
            mealType TEXT NOT NULL,
            calories INTEGER NOT NULL,
            healthClassification TEXT NOT NULL,
            imagePath TEXT,
            timestamp TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending'
          )
        ''');
    }
    if (oldVersion < 8) {
      await db.execute(
        'ALTER TABLE users ADD COLUMN isPendingSync INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('ALTER TABLE users ADD COLUMN plain_password TEXT');
    }
    if (oldVersion < 9) {
      await _normalizePendingApprovalsTable(db);
      await db.execute('''
          CREATE TABLE IF NOT EXISTS teacher_posts(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            teacher_name TEXT NOT NULL,
            type TEXT NOT NULL,
            target_type TEXT NOT NULL,
            target_value TEXT,
            message TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
    }
    if (oldVersion < 10) {
      await db.execute('''
          CREATE TABLE IF NOT EXISTS notification_reads(
            user_id TEXT NOT NULL,
            post_id INTEGER NOT NULL,
            seen_at TEXT NOT NULL,
            PRIMARY KEY(user_id, post_id)
          )
        ''');
    }
    if (oldVersion < 11) {
      await db.execute('''
          CREATE TABLE IF NOT EXISTS session_state(
            key TEXT PRIMARY KEY,
            value TEXT
          )
        ''');
    }
    if (oldVersion < 12) {
      final mealColumns = await db.rawQuery('PRAGMA table_info(meals)');
      final hasPhotoPath = mealColumns.any(
        (column) => (column['name'] as String?) == 'photo_path',
      );
      if (!hasPhotoPath) {
        await db.execute('ALTER TABLE meals ADD COLUMN photo_path TEXT');
      }
    }
    if (oldVersion < 13) {
      await db.execute('''
          CREATE TABLE IF NOT EXISTS quiz_attempt_answers(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            quiz_score_id INTEGER NOT NULL,
            userId TEXT NOT NULL,
            question_index INTEGER NOT NULL,
            question_text TEXT NOT NULL,
            selected_answer TEXT,
            correct_answer TEXT NOT NULL,
            is_correct INTEGER NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');
    }
    if (oldVersion < 14) {
      final tableInfo = await db.rawQuery(
        'PRAGMA table_info(pending_approvals)',
      );
      final hasReviewedAt = tableInfo.any(
        (column) => (column['name'] as String?) == 'reviewed_at',
      );
      if (!hasReviewedAt) {
        await db.execute(
          'ALTER TABLE pending_approvals ADD COLUMN reviewed_at TEXT',
        );
      }
    }
    if (oldVersion < 15) {
      await db.execute('''
          CREATE TABLE IF NOT EXISTS quiz_completions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL,
            quizId TEXT NOT NULL,
            score INTEGER NOT NULL,
            totalQuestions INTEGER NOT NULL,
            completedAt TEXT NOT NULL,
            UNIQUE(userId, quizId)
          )
        ''');
    }
  }

  Future<void> _normalizePendingApprovalsTable(Database db) async {
    final tableInfo = await db.rawQuery("PRAGMA table_info(pending_approvals)");
    if (tableInfo.isEmpty) {
      await db.execute('''
          CREATE TABLE pending_approvals(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id TEXT NOT NULL,
            food_name TEXT NOT NULL,
            meal_type TEXT NOT NULL,
            calories INTEGER NOT NULL,
            health_classification TEXT NOT NULL,
            photo_path TEXT,
            submitted_at TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending'
          )
        ''');
      return;
    }

    final columnNames = tableInfo
        .map((column) => (column['name'] as String?) ?? '')
        .toSet();
    if (columnNames.contains('user_id') &&
        columnNames.contains('food_name') &&
        columnNames.contains('meal_type') &&
        columnNames.contains('submitted_at')) {
      return;
    }

    final oldRows = await db.query('pending_approvals');
    await db.execute(
      'ALTER TABLE pending_approvals RENAME TO pending_approvals_old',
    );

    await db.execute('''
        CREATE TABLE pending_approvals(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id TEXT NOT NULL,
          food_name TEXT NOT NULL,
          meal_type TEXT NOT NULL,
          calories INTEGER NOT NULL,
          health_classification TEXT NOT NULL,
          photo_path TEXT,
          submitted_at TEXT NOT NULL,
          status TEXT NOT NULL DEFAULT 'pending'
        )
      ''');

    for (final row in oldRows) {
      await db.insert('pending_approvals', {
        'id': row['id'],
        'user_id': row['user_id'] ?? row['userId'] ?? '',
        'food_name': row['food_name'] ?? row['mealName'] ?? '',
        'meal_type': row['meal_type'] ?? row['mealType'] ?? '',
        'calories': row['calories'] ?? 0,
        'health_classification':
            row['health_classification'] ??
            row['healthClassification'] ??
            'Unknown',
        'photo_path': row['photo_path'] ?? row['imagePath'],
        'submitted_at':
            row['submitted_at'] ??
            row['timestamp'] ??
            DateTime.now().toIso8601String(),
        'reviewed_at': row['reviewed_at'],
        'status': row['status'] ?? 'pending',
      });
    }

    await db.execute('DROP TABLE pending_approvals_old');
  }

  // Save user to local database
  Future<void> saveUser(
    AppUser user,
    String passwordHash, {
    bool isPendingSync = false,
    String? plainPassword,
  }) async {
    final db = await database;
    await db.insert('users', {
      'uid': user.uid,
      'name': user.name,
      'email': user.email,
      'role': user.role,
      'grade': user.grade,
      'section': user.section,
      'password_hash': passwordHash,
      'isPendingSync': isPendingSync ? 1 : 0,
      'plain_password': plainPassword,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Get user by UID
  Future<AppUser?> getUser(String uid) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'uid = ?',
      whereArgs: [uid],
    );

    if (maps.isEmpty) return null;

    final map = maps.first;
    return AppUser(
      uid: map['uid'],
      name: map['name'],
      email: map['email'],
      role: map['role'],
      grade: map['grade'],
      section: map['section'],
    );
  }

  // Get user by email and password (for offline login)
  Future<AppUser?> getUserByCredentials(
    String email,
    String passwordHash,
  ) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'LOWER(email) = ? AND password_hash = ?',
      whereArgs: [email.trim().toLowerCase(), passwordHash],
    );

    if (maps.isEmpty) return null;

    final map = maps.first;
    return AppUser(
      uid: map['uid'],
      name: map['name'],
      email: map['email'],
      role: map['role'],
      grade: map['grade'],
      section: map['section'],
    );
  }

  Future<AppUser?> getUserByEmail(String email) async {
    final db = await database;
    final maps = await db.query(
      'users',
      where: 'LOWER(email) = ?',
      whereArgs: [email.toLowerCase()],
      limit: 1,
    );

    if (maps.isEmpty) return null;
    final map = maps.first;
    return AppUser(
      uid: map['uid'] as String,
      name: map['name'] as String,
      email: map['email'] as String,
      role: map['role'] as String,
      grade: map['grade'] as String?,
      section: map['section'] as String?,
    );
  }

  Future<void> removeUsersByEmailWithDifferentRole(
    String email,
    String allowedRole,
  ) async {
    final db = await database;
    await db.delete(
      'users',
      where: 'LOWER(email) = ? AND LOWER(role) != ?',
      whereArgs: [email.toLowerCase(), allowedRole.toLowerCase()],
    );
  }

  Future<List<AppUser>> getUsersByRole(String role) async {
    final db = await database;
    final maps = await db.query(
      'users',
      where: 'LOWER(role) = ?',
      whereArgs: [role.toLowerCase()],
      orderBy: 'name ASC',
    );

    return maps
        .map(
          (map) => AppUser(
            uid: map['uid'] as String,
            name: map['name'] as String,
            email: map['email'] as String,
            role: map['role'] as String,
            grade: map['grade'] as String?,
            section: map['section'] as String?,
          ),
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> getAllUserRows() async {
    final db = await database;
    return await db.query('users', orderBy: 'name ASC');
  }

  Future<void> upsertUserProfile(
    AppUser user, {
    String defaultPasswordHash = '__remote_only__',
  }) async {
    final db = await database;

    final byUid = await db.query(
      'users',
      where: 'uid = ?',
      whereArgs: [user.uid],
      limit: 1,
    );

    Map<String, dynamic>? existing = byUid.isNotEmpty ? byUid.first : null;

    if (existing == null) {
      final byEmail = await db.query(
        'users',
        where: 'LOWER(email) = ?',
        whereArgs: [user.email.toLowerCase()],
        limit: 1,
      );
      if (byEmail.isNotEmpty) {
        existing = byEmail.first;
      }
    }

    final existingUid = existing?['uid'] as String?;
    if (existingUid != null && existingUid != user.uid) {
      await db.delete('users', where: 'uid = ?', whereArgs: [existingUid]);
    }

    final passwordHash =
        (existing?['password_hash'] as String?) ?? defaultPasswordHash;
    final isPendingSync = (existing?['isPendingSync'] as int?) ?? 0;
    final plainPassword = existing?['plain_password'] as String?;

    await db.insert('users', {
      'uid': user.uid,
      'name': user.name,
      'email': user.email,
      'role': user.role,
      'grade': user.grade,
      'section': user.section,
      'password_hash': passwordHash,
      'isPendingSync': isPendingSync,
      'plain_password': plainPassword,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Check if user is logged in (cached)
  Future<bool> isUserLoggedIn() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('users', limit: 1);
    return maps.isNotEmpty;
  }

  // Get the logged in user (if any)
  Future<AppUser?> getLoggedInUser() async {
    final db = await database;

    final sessionRows = await db.query(
      'session_state',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['active_uid'],
      limit: 1,
    );

    if (sessionRows.isNotEmpty) {
      final activeUid = sessionRows.first['value'] as String?;
      if (activeUid != null && activeUid.isNotEmpty) {
        final activeUserRows = await db.query(
          'users',
          where: 'uid = ?',
          whereArgs: [activeUid],
          limit: 1,
        );
        if (activeUserRows.isNotEmpty) {
          final map = activeUserRows.first;
          return AppUser(
            uid: map['uid'] as String,
            name: map['name'] as String,
            email: map['email'] as String,
            role: map['role'] as String,
            grade: map['grade'] as String?,
            section: map['section'] as String?,
          );
        }
      }
    }

    final List<Map<String, dynamic>> maps = await db.query('users', limit: 1);

    if (maps.isEmpty) return null;

    final map = maps.first;
    return AppUser(
      uid: map['uid'],
      name: map['name'],
      email: map['email'],
      role: map['role'],
      grade: map['grade'],
      section: map['section'],
    );
  }

  // Delete user (logout)
  Future<void> deleteUser(String uid) async {
    final db = await database;
    await db.delete('users', where: 'uid = ?', whereArgs: [uid]);
  }

  // Clear all users (logout all)
  Future<void> clearAllUsers() async {
    final db = await database;
    await db.delete('users');
    await clearActiveUser();
  }

  Future<void> setActiveUser(String uid) async {
    final db = await database;
    await db.insert('session_state', {
      'key': 'active_uid',
      'value': uid,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getActiveUserId() async {
    final db = await database;
    final rows = await db.query(
      'session_state',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['active_uid'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> clearActiveUser() async {
    final db = await database;
    await db.delete(
      'session_state',
      where: 'key = ?',
      whereArgs: ['active_uid'],
    );
  }

  Future<List<Map<String, dynamic>>> getPendingStudentSignups() async {
    final db = await database;
    return await db.query(
      'users',
      where:
          'role = ? AND isPendingSync = ? AND plain_password IS NOT NULL AND plain_password != ?',
      whereArgs: ['Student', 1, ''],
      orderBy: 'uid ASC',
    );
  }

  // Article methods

  // Save article to local database
  Future<void> saveArticle(Article article) async {
    final db = await database;
    await db.insert('articles', {
      'id': article.id,
      'title': article.title,
      'description': article.description,
      'content': article.content,
      'iconName': article.iconName,
      'iconColor': article.iconColor,
      'order_index': article.order,
      'isSynced': article.isSynced ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Get all articles
  Future<List<Article>> getArticles() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'articles',
      orderBy: 'order_index ASC',
    );

    return maps
        .map(
          (map) => Article(
            id: map['id'],
            title: map['title'],
            description: map['description'],
            content: map['content'],
            iconName: map['iconName'],
            iconColor: map['iconColor'],
            order: map['order_index'],
            isSynced: map['isSynced'] == 1,
          ),
        )
        .toList();
  }

  // Get article by ID
  Future<Article?> getArticle(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'articles',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isEmpty) return null;

    final map = maps.first;
    return Article(
      id: map['id'],
      title: map['title'],
      description: map['description'],
      content: map['content'],
      iconName: map['iconName'],
      iconColor: map['iconColor'],
      order: map['order_index'],
      isSynced: map['isSynced'] == 1,
    );
  }

  // Delete article
  Future<void> deleteArticle(String id) async {
    final db = await database;
    await db.delete('articles', where: 'id = ?', whereArgs: [id]);
  }

  // Clear all articles
  Future<void> clearAllArticles() async {
    final db = await database;
    await db.delete('articles');
  }

  // Sync articles from Firestore
  Future<void> syncArticlesFromFirestore(List<Article> articles) async {
    final db = await database;
    await db.transaction((txn) async {
      // Clear existing articles
      await txn.delete('articles');
      // Insert new ones
      for (final article in articles) {
        await txn.insert('articles', {
          'id': article.id,
          'title': article.title,
          'description': article.description,
          'content': article.content,
          'iconName': article.iconName,
          'iconColor': article.iconColor,
          'order_index': article.order,
          'isSynced': 1, // Mark as synced
        });
      }
    });
  }

  // Meal methods

  // Save meal to local database
  Future<void> saveMeal(Meal meal) async {
    final db = await database;
    await db.insert('meals', {
      'id': meal.id,
      'userId': meal.userId,
      'name': meal.name,
      'type': meal.type,
      'calories': meal.calories,
      'timestamp': meal.timestamp.toIso8601String(),
      'photo_path': meal.photoPath,
      'isSynced': meal.isSynced ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Get all meals for a user
  Future<List<Meal>> getMeals(String userId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'meals',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'timestamp DESC',
    );

    return maps.map((map) => Meal.fromMap(map)).toList();
  }

  // Get meal by ID
  Future<Meal?> getMeal(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'meals',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isEmpty) return null;
    return Meal.fromMap(maps.first);
  }

  // Update meal
  Future<void> updateMeal(Meal meal) async {
    final db = await database;
    await db.update(
      'meals',
      {
        'name': meal.name,
        'type': meal.type,
        'calories': meal.calories,
        'timestamp': meal.timestamp.toIso8601String(),
        'photo_path': meal.photoPath,
        'isSynced': meal.isSynced ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [meal.id],
    );
  }

  // Delete meal
  Future<void> deleteMeal(String id) async {
    final db = await database;
    await db.delete('meals', where: 'id = ?', whereArgs: [id]);
  }

  // Clear all meals
  Future<void> clearAllMeals() async {
    final db = await database;
    await db.delete('meals');
  }

  // Clear meals for one user only.
  Future<void> clearMealsForUser(String userId) async {
    final db = await database;
    await db.delete('meals', where: 'userId = ?', whereArgs: [userId]);
  }

  // User Activity methods
  Future<void> insertUserActivity(
    String userId,
    String activityType,
    int points,
  ) async {
    final db = await database;
    final timestamp = DateTime.now().toIso8601String();
    final date = DateTime.now().toIso8601String().split('T')[0];

    await db.insert('user_activity', {
      'userId': userId,
      'activity_type': activityType,
      'points': points,
      'timestamp': timestamp,
      'date': date,
    });
  }

  /// Inserts an activity record stamped on a specific calendar date (YYYY-MM-DD),
  /// rather than always using today. Used for back-filling missed-day penalties.
  Future<void> insertUserActivityOnDate(
    String userId,
    String activityType,
    int points,
    String dateStr,
  ) async {
    final db = await database;
    await db.insert('user_activity', {
      'userId': userId,
      'activity_type': activityType,
      'points': points,
      'timestamp': '${dateStr}T00:00:00.000',
      'date': dateStr,
    });
  }

  /// Returns the earliest date on which the user has a record of [activityType],
  /// or null if none exists yet.
  Future<DateTime?> getFirstActivityDate(
    String userId,
    String activityType,
  ) async {
    final db = await database;
    final result = await db.query(
      'user_activity',
      where: 'userId = ? AND activity_type = ?',
      whereArgs: [userId, activityType],
      orderBy: 'date ASC',
      limit: 1,
    );
    if (result.isEmpty) return null;
    return DateTime.parse(result.first['date'] as String);
  }

  Future<void> insertUserActivityRecord({
    required String userId,
    required String activityType,
    required int points,
    required String timestamp,
    required String date,
  }) async {
    final db = await database;
    await db.insert('user_activity', {
      'userId': userId,
      'activity_type': activityType,
      'points': points,
      'timestamp': timestamp,
      'date': date,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<Map<String, dynamic>>> getUserActivities(
    String userId, {
    String? date,
  }) async {
    final db = await database;
    if (date != null) {
      return await db.query(
        'user_activity',
        where: 'userId = ? AND date = ?',
        whereArgs: [userId, date],
        orderBy: 'timestamp DESC',
      );
    } else {
      return await db.query(
        'user_activity',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'timestamp DESC',
      );
    }
  }

  Future<int> getUserTotalPoints(String userId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(points) as total FROM user_activity WHERE userId = ?',
      [userId],
    );
    return result.first['total'] as int? ?? 0;
  }

  Future<List<Map<String, dynamic>>> getUserActivitiesInRange(
    String userId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    final start = startDate.toIso8601String().split('T')[0];
    final end = endDate.toIso8601String().split('T')[0];

    return await db.query(
      'user_activity',
      where: 'userId = ? AND date BETWEEN ? AND ?',
      whereArgs: [userId, start, end],
      orderBy: 'date DESC, timestamp DESC',
    );
  }
  Future<bool> wasUserActiveToday(String userId) async {
    final db = await database;
    final today = DateTime.now().toIso8601String().split('T')[0];
    final result = await db.query(
      'user_activity',
      where: 'userId = ? AND date = ?',
      whereArgs: [userId, today],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  Future<bool> hasUserActivityTypeOnDate(
    String userId,
    String activityType,
    String date,
  ) async {
    final db = await database;
    final result = await db.query(
      'user_activity',
      where: 'userId = ? AND activity_type = ? AND date = ?',
      whereArgs: [userId, activityType, date],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  Future<void> clearUserActivities(String userId) async {
    final db = await database;
    await db.delete('user_activity', where: 'userId = ?', whereArgs: [userId]);
  }

  // Quiz Score methods
  Future<void> insertQuizScore(
    String userId,
    int score,
    int totalQuestions,
  ) async {
    await insertQuizScoreWithAnswers(userId, score, totalQuestions, const []);
  }

  Future<int> insertQuizScoreWithAnswers(
    String userId,
    int score,
    int totalQuestions,
    List<Map<String, dynamic>> attemptAnswers,
  ) async {
    final db = await database;
    final percentage = (score / totalQuestions) * 100;
    final timestamp = DateTime.now().toIso8601String();
    final date = DateTime.now().toIso8601String().split('T')[0];

    return db.transaction<int>((txn) async {
      final quizScoreId = await txn.insert('quiz_scores', {
        'userId': userId,
        'score': score,
        'totalQuestions': totalQuestions,
        'percentage': percentage,
        'timestamp': timestamp,
        'date': date,
      });

      if (attemptAnswers.isNotEmpty) {
        final batch = txn.batch();
        for (final attempt in attemptAnswers) {
          batch.insert('quiz_attempt_answers', {
            'quiz_score_id': quizScoreId,
            'userId': userId,
            'question_index': (attempt['question_index'] as int?) ?? 0,
            'question_text': (attempt['question_text'] as String?) ?? '',
            'selected_answer': attempt['selected_answer'] as String?,
            'correct_answer': (attempt['correct_answer'] as String?) ?? '',
            'is_correct': ((attempt['is_correct'] as int?) ?? 0) == 1 ? 1 : 0,
            'timestamp': timestamp,
          });
        }
        await batch.commit(noResult: true);
      }

      return quizScoreId;
    });
  }

  Future<void> insertQuizScoreRecord({
    required String userId,
    required int score,
    required int totalQuestions,
    required double percentage,
    required String timestamp,
    required String date,
  }) async {
    final db = await database;
    await db.insert('quiz_scores', {
      'userId': userId,
      'score': score,
      'totalQuestions': totalQuestions,
      'percentage': percentage,
      'timestamp': timestamp,
      'date': date,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<Map<String, dynamic>>> getQuizAttemptAnswers(
    int quizScoreId,
  ) async {
    final db = await database;
    return db.query(
      'quiz_attempt_answers',
      where: 'quiz_score_id = ?',
      whereArgs: [quizScoreId],
      orderBy: 'question_index ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getUserQuizScores(String userId) async {
    final db = await database;
    return await db.query(
      'quiz_scores',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'timestamp DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getUserQuizScoresInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final startDate = start.toIso8601String().split('T')[0];
    final endDate = end.toIso8601String().split('T')[0];
    return await db.query(
      'quiz_scores',
      where: 'userId = ? AND date BETWEEN ? AND ?',
      whereArgs: [userId, startDate, endDate],
      orderBy: 'timestamp DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllQuizScores() async {
    final db = await database;
    return await db.query('quiz_scores', orderBy: 'timestamp DESC');
  }

  Future<List<Map<String, dynamic>>> getAllQuizScoresInRange(
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final startDate = start.toIso8601String().split('T')[0];
    final endDate = end.toIso8601String().split('T')[0];
    return await db.query(
      'quiz_scores',
      where: 'date BETWEEN ? AND ?',
      whereArgs: [startDate, endDate],
      orderBy: 'timestamp DESC',
    );
  }

  Future<Map<String, dynamic>?> getLatestQuizScore(String userId) async {
    final db = await database;
    final result = await db.query(
      'quiz_scores',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'timestamp DESC',
      limit: 1,
    );
    return result.isNotEmpty ? result.first : null;
  }

  Future<double> getUserAverageScore(String userId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT AVG(percentage) as average FROM quiz_scores WHERE userId = ?',
      [userId],
    );
    return result.first['average'] as double? ?? 0.0;
  }

  // Article Read methods
  Future<void> markArticleAsRead(String userId, String articleId) async {
    final db = await database;
    final timestamp = DateTime.now().toIso8601String();
    final date = DateTime.now().toIso8601String().split('T')[0];

    try {
      await db.insert('article_reads', {
        'userId': userId,
        'articleId': articleId,
        'timestamp': timestamp,
        'date': date,
      });
    } catch (e) {
      // UNIQUE constraint failed - article already read today, ignore
    }
  }

  Future<void> insertArticleReadRecord({
    required String userId,
    required String articleId,
    required String timestamp,
    required String date,
  }) async {
    final db = await database;
    await db.insert('article_reads', {
      'userId': userId,
      'articleId': articleId,
      'timestamp': timestamp,
      'date': date,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<Map<String, dynamic>>> getUserArticleReads(String userId) async {
    final db = await database;
    return await db.query(
      'article_reads',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'timestamp DESC',
    );
  }

  Future<bool> hasUserReadArticle(String userId, String articleId) async {
    final db = await database;
    final today = DateTime.now().toIso8601String().split('T')[0];
    final result = await db.query(
      'article_reads',
      where: 'userId = ? AND articleId = ? AND date = ?',
      whereArgs: [userId, articleId, today],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  Future<int> getUserArticlesReadToday(String userId) async {
    final db = await database;
    final today = DateTime.now().toIso8601String().split('T')[0];
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM article_reads WHERE userId = ? AND date = ?',
      [userId, today],
    );
    return result.first['count'] as int? ?? 0;
  }

  Future<int> getUserTotalArticlesRead(String userId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(DISTINCT articleId) as count FROM article_reads WHERE userId = ?',
      [userId],
    );
    return result.first['count'] as int? ?? 0;
  }

  // Weekly meal methods
  Future<List<Map<String, dynamic>>> getUserMealsThisWeek(String userId) async {
    final db = await database;
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final startDate = DateTime(
      startOfWeek.year,
      startOfWeek.month,
      startOfWeek.day,
    );
    final endDate = startDate.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );

    final start = startDate.toIso8601String().split('T')[0];
    final end = endDate.toIso8601String().split('T')[0];

    return await db.query(
      'meals',
      where: 'userId = ? AND date(timestamp) BETWEEN ? AND ?',
      whereArgs: [userId, start, end],
      orderBy: 'timestamp DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getUserMealsInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final startDate = start.toIso8601String().split('T')[0];
    final endDate = end.toIso8601String().split('T')[0];
    return await db.query(
      'meals',
      where: 'userId = ? AND date(timestamp) BETWEEN ? AND ?',
      whereArgs: [userId, startDate, endDate],
      orderBy: 'timestamp DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllMealsThisWeek() async {
    final db = await database;
    final now = DateTime.now();
    final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
    final startDate = DateTime(
      startOfWeek.year,
      startOfWeek.month,
      startOfWeek.day,
    );
    final endDate = startDate.add(
      const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
    );

    final start = startDate.toIso8601String().split('T')[0];
    final end = endDate.toIso8601String().split('T')[0];

    return await db.query(
      'meals',
      where: 'date(timestamp) BETWEEN ? AND ?',
      whereArgs: [start, end],
      orderBy: 'timestamp DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getAllMealsInRange(
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final startDate = start.toIso8601String().split('T')[0];
    final endDate = end.toIso8601String().split('T')[0];
    return await db.query(
      'meals',
      where: 'date(timestamp) BETWEEN ? AND ?',
      whereArgs: [startDate, endDate],
      orderBy: 'timestamp DESC',
    );
  }

  Future<DateTime?> getLatestMealTimestamp(String userId) async {
    final db = await database;
    final result = await db.query(
      'meals',
      columns: ['timestamp'],
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'timestamp DESC',
      limit: 1,
    );
    if (result.isEmpty) return null;
    final raw = result.first['timestamp'] as String?;
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  // Pending approvals methods
  Future<void> submitMealForApproval(
    String userId,
    String mealName,
    String mealType,
    int calories,
    String healthClassification,
    String? imagePath,
  ) async {
    final db = await database;
    final timestamp = DateTime.now().toIso8601String();

    await db.insert('pending_approvals', {
      'user_id': userId,
      'food_name': mealName,
      'meal_type': mealType,
      'calories': calories,
      'health_classification': healthClassification,
      'photo_path': imagePath,
      'submitted_at': timestamp,
      'status': 'pending',
    });
  }

  Future<List<PendingApproval>> getPendingApprovals() async {
    final db = await database;
    final maps = await db.query(
      'pending_approvals',
      where: 'status = ?',
      whereArgs: ['pending'],
      orderBy: 'submitted_at DESC',
    );
    return maps.map((map) => PendingApproval.fromMap(map)).toList();
  }

  Future<List<PendingApproval>> getUserPendingApprovals(String userId) async {
    final db = await database;
    final maps = await db.query(
      'pending_approvals',
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, 'pending'],
      orderBy: 'submitted_at DESC',
    );
    return maps.map((map) => PendingApproval.fromMap(map)).toList();
  }

  Future<List<PendingApproval>> getUserRejectedApprovals(String userId) async {
    final db = await database;
    final maps = await db.query(
      'pending_approvals',
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, 'rejected'],
      orderBy: 'submitted_at DESC',
    );
    return maps.map((map) => PendingApproval.fromMap(map)).toList();
  }

  Future<void> approveMeal(int approvalId) async {
    final db = await database;

    // Get the approval details
    final approval = await db.query(
      'pending_approvals',
      where: 'id = ?',
      whereArgs: [approvalId],
      limit: 1,
    );

    if (approval.isNotEmpty) {
      final meal = approval.first;

      // Insert into meals table
      await db.insert('meals', {
        'id': 'approved_${DateTime.now().millisecondsSinceEpoch}',
        'userId': meal['user_id'],
        'name': meal['food_name'],
        'type': meal['meal_type'],
        'calories': meal['calories'],
        'timestamp': meal['submitted_at'],
        'photo_path': meal['photo_path'],
        'isSynced': 0,
      });

      // Update approval status
      final reviewedAt = DateTime.now().toIso8601String();
      await db.update(
        'pending_approvals',
        {'status': 'approved', 'reviewed_at': reviewedAt},
        where: 'id = ?',
        whereArgs: [approvalId],
      );
    }
  }

  Future<void> rejectMeal(int approvalId) async {
    final db = await database;
    final reviewedAt = DateTime.now().toIso8601String();
    await db.update(
      'pending_approvals',
      {'status': 'rejected', 'reviewed_at': reviewedAt},
      where: 'id = ?',
      whereArgs: [approvalId],
    );
  }

  Future<int> getPendingApprovalsCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM pending_approvals WHERE status = ?',
      ['pending'],
    );
    return result.first['count'] as int? ?? 0;
  }

  Future<int> getCompletedApprovalsCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM pending_approvals WHERE status = ?',
      ['approved'],
    );
    return result.first['count'] as int? ?? 0;
  }

  Future<int> getCompletedApprovalsCountForToday() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    return getCompletedApprovalsCountInRange(start, end);
  }

  Future<int> getCompletedApprovalsCountInRange(
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) as count
      FROM pending_approvals
      WHERE status = ?
        AND reviewed_at IS NOT NULL
        AND reviewed_at >= ?
        AND reviewed_at < ?
      ''',
      ['approved', start.toIso8601String(), end.toIso8601String()],
    );
    return result.first['count'] as int? ?? 0;
  }

  Future<int> getDistinctPendingStudentsCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(DISTINCT user_id) as count FROM pending_approvals WHERE status = ?',
      ['pending'],
    );
    return result.first['count'] as int? ?? 0;
  }

  Future<void> saveTeacherPost({
    required String teacherName,
    required String type,
    required String targetType,
    String? targetValue,
    required String message,
  }) async {
    final db = await database;

    if (type == 'question') {
      // Keep only the latest teacher quiz per audience target.
      final where = targetValue == null
          ? 'type = ? AND target_type = ? AND target_value IS NULL'
          : 'type = ? AND target_type = ? AND target_value = ?';
      final whereArgs = targetValue == null
          ? <Object?>['question', targetType]
          : <Object?>['question', targetType, targetValue];
      await db.delete('teacher_posts', where: where, whereArgs: whereArgs);
    }

    await db.insert('teacher_posts', {
      'teacher_name': teacherName,
      'type': type,
      'target_type': targetType,
      'target_value': targetValue,
      'message': message,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> getTeacherPosts({String? type}) async {
    final db = await database;
    if (type == null) {
      return await db.query('teacher_posts', orderBy: 'created_at DESC');
    }
    return await db.query(
      'teacher_posts',
      where: 'type = ?',
      whereArgs: [type],
      orderBy: 'created_at DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getTeacherPostsForStudent({
    required String userId,
    String? section,
    String? type,
  }) async {
    final db = await database;
    final rows = await db.query(
      'teacher_posts',
      where: type == null ? null : 'type = ?',
      whereArgs: type == null ? null : [type],
      orderBy: 'created_at DESC',
    );

    return rows.where((row) {
      final targetType = (row['target_type'] as String?) ?? 'all';
      final targetValue = row['target_value'] as String?;
      if (targetType == 'all') return true;
      if (targetType == 'section') return targetValue == section;
      if (targetType == 'student') return targetValue == userId;
      return false;
    }).toList();
  }

  Future<Set<int>> getSeenTeacherPostIds(String userId) async {
    final db = await database;
    final rows = await db.query(
      'notification_reads',
      columns: ['post_id'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return rows.map((row) => row['post_id']).whereType<int>().toSet();
  }

  Future<void> markTeacherPostsAsSeen(String userId, List<int> postIds) async {
    if (postIds.isEmpty) return;
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      for (final id in postIds) {
        await txn.insert('notification_reads', {
          'user_id': userId,
          'post_id': id,
          'seen_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    });
  }

  // ── Quiz completions ───────────────────────────────────────────────────────

  Future<bool> hasCompletedQuiz(String userId, String quizId) async {
    final db = await database;
    final rows = await db.query(
      'quiz_completions',
      where: 'userId = ? AND quizId = ?',
      whereArgs: [userId, quizId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<Map<String, dynamic>?> getQuizCompletion(
    String userId,
    String quizId,
  ) async {
    final db = await database;
    final rows = await db.query(
      'quiz_completions',
      where: 'userId = ? AND quizId = ?',
      whereArgs: [userId, quizId],
      limit: 1,
    );
    return rows.isNotEmpty ? rows.first : null;
  }

  Future<void> saveQuizCompletion(
    String userId,
    String quizId,
    int score,
    int totalQuestions,
  ) async {
    final db = await database;
    await db.insert(
      'quiz_completions',
      {
        'userId': userId,
        'quizId': quizId,
        'score': score,
        'totalQuestions': totalQuestions,
        'completedAt': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
}
