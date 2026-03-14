import 'package:flutter/material.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../../data/repositories/quiz_repository.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../../data/models/quiz.dart';

class QuizPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const QuizPage({super.key, this.bottomNavController});

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  int currentQuestion = 0;
  Map<int, String> selectedAnswers = {};
  bool _quizCompleted = false;
  int _finalScore = 0;
  final QuizRepository _quizRepo = QuizRepository();
  List<QuizQuestion> _activeQuestions = [];
  String? _activeTeacherQuizTitle;
  String _currentQuizId = 'default';
  bool _isPreviousResult = false;

  @override
  void initState() {
    super.initState();
    _activeQuestions = List<QuizQuestion>.from(_defaultQuestions);
    _loadTeacherQuiz();
  }

  Future<void> _loadTeacherQuiz() async {
    final authController = Provider.of<AuthController>(context, listen: false);
    final user = await authController.currentUser;
    if (user == null) return;

    final localUser = await _quizRepo.getUser(user.uid);
    final effectiveSection = ((localUser?.section ?? user.section) ?? '')
        .trim();

    final posts = await _quizRepo.getTeacherQuizForStudent(
      userId: user.uid,
      section: effectiveSection.isEmpty ? null : effectiveSection,
    );

    QuizQuestion? teacherQuiz;
    String? teacherQuizTitle;
    String quizId = 'default';

    if (posts.isNotEmpty) {
      teacherQuiz = _parseTeacherQuiz(posts.first);
      if (teacherQuiz != null) {
        quizId = (posts.first['id'] as int?)?.toString() ?? 'default';
        teacherQuizTitle = ((posts.first['message'] as String?) ?? '')
            .split('\n')
            .map((line) => line.trim())
            .firstWhere(
              (line) => line.isNotEmpty,
              orElse: () => 'Teacher Quiz',
            );
      }
    }

    // Check if the student already completed this quiz.
    final completion = await _quizRepo.getQuizCompletion(user.uid, quizId);

    if (!mounted) return;

    if (completion != null) {
      // Student already completed — show their previous result, lock retake.
      setState(() {
        _activeQuestions = teacherQuiz != null
            ? [teacherQuiz]
            : List<QuizQuestion>.from(_defaultQuestions);
        _activeTeacherQuizTitle = teacherQuizTitle;
        _currentQuizId = quizId;
        _finalScore = (completion['score'] as int?) ?? 0;
        _quizCompleted = true;
        _isPreviousResult = true;
        // Keep selectedAnswers empty — review only shows score.
      });
    } else {
      // First attempt — fresh state.
      setState(() {
        _activeQuestions = teacherQuiz != null
            ? [teacherQuiz]
            : List<QuizQuestion>.from(_defaultQuestions);
        _activeTeacherQuizTitle = teacherQuizTitle;
        _currentQuizId = quizId;
        currentQuestion = 0;
        selectedAnswers.clear();
        _quizCompleted = false;
        _finalScore = 0;
        _isPreviousResult = false;
      });
    }
  }

  final List<QuizQuestion> _defaultQuestions = [
    QuizQuestion(
      question:
          'Which nutrient is primarily responsible for building and repairing tissues in the body?',
      options: ['Carbohydrates', 'Fats', 'Proteins', 'Vitamins'],
      correctAnswer: 'Proteins',
    ),
    QuizQuestion(
      question: 'What is the main source of energy for the body?',
      options: ['Proteins', 'Vitamins', 'Carbohydrates', 'Minerals'],
      correctAnswer: 'Carbohydrates',
    ),
    QuizQuestion(
      question: 'Which vitamin is known as the "sunshine vitamin"?',
      options: ['Vitamin A', 'Vitamin B12', 'Vitamin C', 'Vitamin D'],
      correctAnswer: 'Vitamin D',
    ),
    QuizQuestion(
      question: 'How many glasses of water should you drink daily?',
      options: ['2-3 glasses', '4-5 glasses', '6-8 glasses', '10-12 glasses'],
      correctAnswer: '6-8 glasses',
    ),
    QuizQuestion(
      question: 'Which nutrient helps absorb vitamins A, D, E, and K?',
      options: ['Carbohydrates', 'Proteins', 'Fats', 'Water'],
      correctAnswer: 'Fats',
    ),
    QuizQuestion(
      question: 'What is the recommended daily fiber intake for adults?',
      options: ['10-15g', '25-30g', '40-45g', '50-60g'],
      correctAnswer: '25-30g',
    ),
    QuizQuestion(
      question: 'Which mineral is essential for healthy bones and teeth?',
      options: ['Iron', 'Calcium', 'Sodium', 'Potassium'],
      correctAnswer: 'Calcium',
    ),
    QuizQuestion(
      question:
          'What percentage of your plate should be fruits and vegetables?',
      options: ['25%', '33%', '50%', '75%'],
      correctAnswer: '50%',
    ),
  ];

  void _selectAnswer(String answer) {
    setState(() {
      selectedAnswers[currentQuestion] = answer;
    });
  }

  void _nextQuestion() {
    if (currentQuestion < _activeQuestions.length - 1) {
      setState(() {
        currentQuestion++;
      });
    }
  }

  void _previousQuestion() {
    if (currentQuestion > 0) {
      setState(() {
        currentQuestion--;
      });
    }
  }

  Future<void> _submitQuiz() async {
    int correctAnswers = 0;
    for (int i = 0; i < _activeQuestions.length; i++) {
      if (selectedAnswers[i] == _activeQuestions[i].correctAnswer) {
        correctAnswers++;
      }
    }

    setState(() {
      _finalScore = correctAnswers;
      _quizCompleted = true;
      _isPreviousResult = false;
    });

    // Save score to database
    final authController = Provider.of<AuthController>(context, listen: false);
    final user = await authController.currentUser;
    if (user != null) {
      final attemptAnswers = List<Map<String, dynamic>>.generate(
        _activeQuestions.length,
        (index) {
          final question = _activeQuestions[index];
          final selected = selectedAnswers[index];
          final isCorrect = selected == question.correctAnswer;
          return {
            'question_index': index,
            'question_text': question.question,
            'selected_answer': selected,
            'correct_answer': question.correctAnswer,
            'is_correct': isCorrect ? 1 : 0,
          };
        },
      );

      await _quizRepo.insertQuizScoreWithAnswers(
        user.uid,
        correctAnswers,
        _activeQuestions.length,
        attemptAnswers,
      );

      // Lock this quiz — student may not retake.
      await _quizRepo.saveQuizCompletion(
        user.uid,
        _currentQuizId,
        correctAnswers,
        _activeQuestions.length,
      );
    }
  }

  QuizQuestion? _parseTeacherQuiz(Map<String, dynamic> post) {
    final message = (post['message'] as String?)?.trim() ?? '';
    if (message.isEmpty) return null;

    final lines = message.split('\n').map((line) => line.trim()).toList();
    final questionText = lines.firstWhere(
      (line) => line.isNotEmpty,
      orElse: () => '',
    );
    if (questionText.isEmpty) return null;

    final options = <String>[];
    var inOptions = false;
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (lower.startsWith('options:')) {
        inOptions = true;
        continue;
      }
      if (inOptions && line.startsWith('- ')) {
        options.add(line.substring(2).trim());
        continue;
      }
      if (inOptions && !line.startsWith('- ') && line.isNotEmpty) {
        inOptions = false;
      }
    }

    final correctLine = lines.firstWhere(
      (line) => line.toLowerCase().startsWith('correct answer:'),
      orElse: () => '',
    );
    final correctAnswer = correctLine.isEmpty
        ? ''
        : correctLine.substring('Correct Answer:'.length).trim();

    if (options.length < 2 || correctAnswer.isEmpty) {
      return null;
    }
    if (!options.contains(correctAnswer)) {
      return null;
    }

    return QuizQuestion(
      question: questionText,
      options: options,
      correctAnswer: correctAnswer,
    );
  }

  Widget _buildQuizContent(BuildContext context) {
    if (_quizCompleted) {
      return _buildQuizResults(context);
    }

    final question = _activeQuestions[currentQuestion];
    final progress = (currentQuestion + 1) / _activeQuestions.length;

    return Column(
      children: [
        if (_activeTeacherQuizTitle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Latest Teacher Quiz',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text('• $_activeTeacherQuizTitle'),
                ],
              ),
            ),
          ),

        // Progress Bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            children: [
              LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.grey[200],
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF8B4513),
                ),
                minHeight: 8,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Question ${currentQuestion + 1} of ${_activeQuestions.length}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Question and Options
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${currentQuestion + 1}. ${question.question}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                ...question.options.map((option) {
                  final isSelected = selectedAnswers[currentQuestion] == option;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: InkWell(
                      onTap: () => _selectAnswer(option),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFFFEBCD)
                              : Colors.white,
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF8B4513)
                                : Colors.grey[300]!,
                            width: isSelected ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFF8B4513)
                                      : Colors.grey[400]!,
                                  width: 2,
                                ),
                                color: isSelected
                                    ? const Color(0xFF8B4513)
                                    : Colors.white,
                              ),
                              child: isSelected
                                  ? const Center(
                                      child: Icon(
                                        Icons.circle,
                                        size: 10,
                                        color: Colors.white,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                option,
                                style: TextStyle(
                                  fontSize: 15,
                                  color: isSelected
                                      ? const Color(0xFF8B4513)
                                      : Colors.black87,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),

        // Navigation Buttons
        Container(
          padding: const EdgeInsets.all(24.0),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: currentQuestion > 0 ? _previousQuestion : null,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: BorderSide(
                      color: currentQuestion > 0
                          ? const Color(0xFF8B4513)
                          : Colors.grey[300]!,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Previous',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: currentQuestion > 0
                          ? const Color(0xFF8B4513)
                          : Colors.grey[400],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: selectedAnswers[currentQuestion] != null
                      ? (currentQuestion < _activeQuestions.length - 1
                            ? _nextQuestion
                            : _submitQuiz)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B4513),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    disabledBackgroundColor: Colors.grey[300],
                  ),
                  child: Text(
                    currentQuestion < _activeQuestions.length - 1
                        ? 'Next'
                        : 'Submit Quiz',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: selectedAnswers[currentQuestion] != null
                          ? Colors.white
                          : Colors.grey[500],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuizResults(BuildContext context) {
    final percentage = (_finalScore / _activeQuestions.length) * 100;
    final isPassed = percentage >= 70; // 70% passing grade

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
          // ── Already-completed notice ───────────────────────────────────────
          if (_isPreviousResult)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3CD),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD966)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_outline, size: 18, color: Color(0xFFB8860B)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You have already completed this quiz. Retakes are not allowed.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF7A5F00),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Results header
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isPassed ? Colors.green.shade50 : Colors.orange.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isPassed
                    ? Colors.green.shade200
                    : Colors.orange.shade200,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  isPassed ? Icons.check_circle : Icons.warning,
                  size: 64,
                  color: isPassed ? Colors.green : Colors.orange,
                ),
                const SizedBox(height: 16),
                Text(
                  isPassed ? 'Congratulations!' : 'Keep Learning!',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: isPassed
                        ? Colors.green.shade800
                        : Colors.orange.shade800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You scored $_finalScore out of ${_activeQuestions.length} questions',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  '${percentage.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: isPassed
                        ? Colors.green.shade800
                        : Colors.orange.shade800,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Detailed results — only shown for the current attempt
          if (!_isPreviousResult) ...[
            const Text(
              'Question Review',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 16),

            ...List.generate(_activeQuestions.length, (index) {
            final question = _activeQuestions[index];
            final userAnswer = selectedAnswers[index];
            final isCorrect = userAnswer == question.correctAnswer;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isCorrect
                      ? Colors.green.shade200
                      : Colors.red.shade200,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isCorrect ? Icons.check_circle : Icons.cancel,
                        color: isCorrect ? Colors.green : Colors.red,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Question ${index + 1}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(question.question, style: const TextStyle(fontSize: 14)),
                  const SizedBox(height: 8),
                  Text(
                    'Your answer: $userAnswer',
                    style: TextStyle(
                      fontSize: 12,
                      color: isCorrect
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                    ),
                  ),
                  if (!isCorrect) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Correct answer: ${question.correctAnswer}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.green.shade700,
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
          ],  // end if (!_isPreviousResult)

          const SizedBox(height: 24),

          // Action buttons
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8B4513),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Back to Dashboard',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppTopBar(
      title: 'Quiz Section',
      controller: widget.bottomNavController,
      showNotification: false,
    );

    if (widget.bottomNavController != null) {
      return BaseScaffold(
        controller: widget.bottomNavController!,
        appBar: appBar,
        body: _buildQuizContent(context),
        showBottomNav: false,
      );
    }

    return Scaffold(appBar: appBar, body: _buildQuizContent(context));
  }
}
