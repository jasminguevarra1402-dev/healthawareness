class PendingApproval {
  final int? id;
  final String userId;
  final String foodName;
  final String mealType;
  final int calories;
  final String healthClassification;
  final String? photoPath;
  final DateTime submittedAt;
  final String status;

  PendingApproval({
    this.id,
    required this.userId,
    required this.foodName,
    required this.mealType,
    required this.calories,
    required this.healthClassification,
    this.photoPath,
    required this.submittedAt,
    this.status = 'pending',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'food_name': foodName,
      'meal_type': mealType,
      'calories': calories,
      'health_classification': healthClassification,
      'photo_path': photoPath,
      'submitted_at': submittedAt.toIso8601String(),
      'status': status,
    };
  }

  factory PendingApproval.fromMap(Map<String, dynamic> map) {
    return PendingApproval(
      id: map['id'],
      userId: map['user_id'],
      foodName: map['food_name'],
      mealType: map['meal_type'],
      calories: map['calories'],
      healthClassification: map['health_classification'],
      photoPath: map['photo_path'],
      submittedAt: DateTime.parse(map['submitted_at']),
      status: map['status'] ?? 'pending',
    );
  }
}
