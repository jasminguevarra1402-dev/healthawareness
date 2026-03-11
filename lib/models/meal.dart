class Meal {
  final String? id;
  final String userId;
  final String name;
  final String type; // breakfast, lunch, dinner, snack
  final int calories;
  final DateTime timestamp;
  final String? photoPath;
  final bool isSynced;

  Meal({
    this.id,
    required this.userId,
    required this.name,
    required this.type,
    required this.calories,
    required this.timestamp,
    this.photoPath,
    this.isSynced = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'name': name,
      'type': type,
      'calories': calories,
      'timestamp': timestamp.toIso8601String(),
      'photo_path': photoPath,
      'isSynced': isSynced ? 1 : 0,
    };
  }

  factory Meal.fromMap(Map<String, dynamic> map) {
    return Meal(
      id: map['id'],
      userId: map['userId'],
      name: map['name'],
      type: map['type'],
      calories: map['calories'],
      timestamp: DateTime.parse(map['timestamp']),
      photoPath: map['photo_path'] as String?,
      isSynced: map['isSynced'] == 1,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'name': name,
      'type': type,
      'calories': calories,
      'timestamp': timestamp.toIso8601String(),
      'photo_path': photoPath,
    };
  }

  factory Meal.fromFirestore(String id, Map<String, dynamic> data) {
    return Meal(
      id: id,
      userId: data['userId'],
      name: data['name'],
      type: data['type'],
      calories: data['calories'],
      timestamp: DateTime.parse(data['timestamp']),
      photoPath: data['photo_path'] as String?,
      isSynced: true,
    );
  }

  Meal copyWith({
    String? id,
    String? userId,
    String? name,
    String? type,
    int? calories,
    DateTime? timestamp,
    String? photoPath,
    bool? isSynced,
  }) {
    return Meal(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      type: type ?? this.type,
      calories: calories ?? this.calories,
      timestamp: timestamp ?? this.timestamp,
      photoPath: photoPath ?? this.photoPath,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
