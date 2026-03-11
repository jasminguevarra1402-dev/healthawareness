class QuizQuestion {
  final String? id;
  final String question;
  final List<String> options;
  final String correctAnswer;
  final int order;

  QuizQuestion({
    this.id,
    required this.question,
    required this.options,
    required this.correctAnswer,
    required this.order,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'question': question,
      'options': options.join('|'),
      'correctAnswer': correctAnswer,
      'order': order,
    };
  }

  factory QuizQuestion.fromMap(Map<String, dynamic> map) {
    return QuizQuestion(
      id: map['id'],
      question: map['question'],
      options: map['options'].split('|'),
      correctAnswer: map['correctAnswer'],
      order: map['order'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'question': question,
      'options': options,
      'correctAnswer': correctAnswer,
      'order': order,
    };
  }

  factory QuizQuestion.fromFirestore(String id, Map<String, dynamic> data) {
    return QuizQuestion(
      id: id,
      question: data['question'],
      options: List<String>.from(data['options']),
      correctAnswer: data['correctAnswer'],
      order: data['order'],
    );
  }
}

class QuizResult {
  final String? id;
  final String userId;
  final int score;
  final int totalQuestions;
  final DateTime timestamp;
  final bool isSynced;

  QuizResult({
    this.id,
    required this.userId,
    required this.score,
    required this.totalQuestions,
    required this.timestamp,
    this.isSynced = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'score': score,
      'totalQuestions': totalQuestions,
      'timestamp': timestamp.toIso8601String(),
      'isSynced': isSynced ? 1 : 0,
    };
  }

  factory QuizResult.fromMap(Map<String, dynamic> map) {
    return QuizResult(
      id: map['id'],
      userId: map['userId'],
      score: map['score'],
      totalQuestions: map['totalQuestions'],
      timestamp: DateTime.parse(map['timestamp']),
      isSynced: map['isSynced'] == 1,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'score': score,
      'totalQuestions': totalQuestions,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory QuizResult.fromFirestore(String id, Map<String, dynamic> data) {
    return QuizResult(
      id: id,
      userId: data['userId'],
      score: data['score'],
      totalQuestions: data['totalQuestions'],
      timestamp: DateTime.parse(data['timestamp']),
      isSynced: true,
    );
  }

  double get percentage =>
      totalQuestions > 0 ? (score / totalQuestions) * 100 : 0;
}
