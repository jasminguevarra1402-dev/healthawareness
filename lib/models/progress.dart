class Progress {
  final String? id;
  final String userId;
  final String metric; // weight, calories_consumed, calories_burned, etc.
  final double value;
  final DateTime timestamp;
  final bool isSynced;

  Progress({
    this.id,
    required this.userId,
    required this.metric,
    required this.value,
    required this.timestamp,
    this.isSynced = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'metric': metric,
      'value': value,
      'timestamp': timestamp.toIso8601String(),
      'isSynced': isSynced ? 1 : 0,
    };
  }

  factory Progress.fromMap(Map<String, dynamic> map) {
    return Progress(
      id: map['id'],
      userId: map['userId'],
      metric: map['metric'],
      value: map['value'].toDouble(),
      timestamp: DateTime.parse(map['timestamp']),
      isSynced: map['isSynced'] == 1,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'metric': metric,
      'value': value,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory Progress.fromFirestore(String id, Map<String, dynamic> data) {
    return Progress(
      id: id,
      userId: data['userId'],
      metric: data['metric'],
      value: data['value'].toDouble(),
      timestamp: DateTime.parse(data['timestamp']),
      isSynced: true,
    );
  }

  Progress copyWith({
    String? id,
    String? userId,
    String? metric,
    double? value,
    DateTime? timestamp,
    bool? isSynced,
  }) {
    return Progress(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      metric: metric ?? this.metric,
      value: value ?? this.value,
      timestamp: timestamp ?? this.timestamp,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
