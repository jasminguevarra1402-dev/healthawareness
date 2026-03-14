import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/auth_controller.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/models/user.dart';

class TeacherSendMessagesPage extends StatefulWidget {
  const TeacherSendMessagesPage({super.key});

  @override
  State<TeacherSendMessagesPage> createState() =>
      _TeacherSendMessagesPageState();
}

class _TeacherSendMessagesPageState extends State<TeacherSendMessagesPage> {
  final NotificationRepository _notifRepo = NotificationRepository();
  final TextEditingController _quoteController = TextEditingController();
  final TextEditingController _additionalMessageController =
      TextEditingController();
  final TextEditingController _reminderMessageController =
      TextEditingController();

  String _activeTab = 'quote';
  String _recipient = 'all';
  String _selectedSection = 'orchid';
  String? _selectedStudentUid;

  String _quoteText = '';
  bool _templatesExpanded = false;

  String _reminderType = '';
  String _reminderMessage = '';
  bool _isRecurring = false;
  String _frequency = 'daily';
  TimeOfDay _reminderTime = const TimeOfDay(hour: 7, minute: 30);
  List<String> _selectedDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

  String _questionType = '';
  String _questionText = '';
  List<String> _options = ['', ''];
  String? _correctAnswer;
  bool _requireAnswer = false;
  bool _anonymous = false;
  bool _showResults = false;

  bool _isSending = false;
  String _teacherName = 'Teacher';
  List<AppUser> _students = [];

  static const List<String> _sections = [
    'orchid',
    'tulips',
    'daffodil',
    'hibiscus',
  ];
  static const List<String> _quoteTemplates = [
    'Health is wealth. Make good choices today.',
    'Your body is your temple. Treat it well.',
    'Small changes lead to big results.',
    'Every meal is a new opportunity to nourish yourself.',
    'Progress, not perfection, is what matters.',
  ];

  static const Map<String, String> _reminderTypes = {
    'breakfast':
        "Good morning! Don't forget to log your breakfast before 10 AM. Your health journey starts with breakfast!",
    'lunch':
        'Time for lunch! Remember to log your meal and make healthy choices.',
    'water': 'Stay hydrated! Have you had enough water today?',
    'meals': "Don't forget to complete logging all your meals for today!",
    'quiz':
        "This week's nutrition quiz is ready! Take it now to test your knowledge.",
    'custom': '',
  };

  static const List<String> _questionTypes = [
    'Quick poll (Yes/No)',
    'Multiple choice',
    'Open-ended',
    'Feedback request',
  ];

  static const List<String> _days = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  void initState() {
    super.initState();
    _quoteController.text = _quoteText;
    _additionalMessageController.text = '';
    _reminderMessageController.text = _reminderMessage;
    _loadTeacherAndStudents();
  }

  @override
  void dispose() {
    _quoteController.dispose();
    _additionalMessageController.dispose();
    _reminderMessageController.dispose();
    super.dispose();
  }

  Future<void> _loadTeacherAndStudents() async {
    final auth = Provider.of<AuthController>(context, listen: false);
    final currentUser = await auth.currentUser;
    final students = await _notifRepo.getUsersByRole('Student');
    students.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );

    if (!mounted) return;
    setState(() {
      _teacherName = (currentUser?.name.isNotEmpty ?? false)
          ? currentUser!.name
          : 'Teacher';
      _students = students;
    });
  }

  String _title() {
    switch (_activeTab) {
      case 'reminders':
        return 'Send Reminder';
      case 'question':
        return 'Send Question';
      case 'quote':
      default:
        return 'Post Daily Quote';
    }
  }

  String _recipientText() {
    if (_recipient == 'all') return 'All Students';
    if (_recipient == 'section') return 'Section $_selectedSection';
    if (_recipient == 'individual' && _selectedStudentUid != null) {
      return _studentNameByUid(_selectedStudentUid!);
    }
    return 'Recipients';
  }

  String _studentNameByUid(String uid) {
    for (final student in _students) {
      if (student.uid == uid) return student.name;
    }
    return uid;
  }

  void _toggleDay(String day) {
    setState(() {
      if (_selectedDays.contains(day)) {
        _selectedDays = _selectedDays.where((d) => d != day).toList();
      } else {
        _selectedDays = [..._selectedDays, day];
      }
    });
  }

  void _addOption() {
    if (_options.length >= 4) return;
    setState(() => _options = [..._options, '']);
  }

  void _removeOption(int index) {
    if (_options.length <= 2) return;
    setState(() {
      final removedValue = _options[index];
      _options = _options
          .asMap()
          .entries
          .where((entry) => entry.key != index)
          .map((entry) => entry.value)
          .toList();
      if (_correctAnswer == removedValue) {
        _correctAnswer = null;
      }
    });
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked == null) return;
    setState(() => _reminderTime = picked);
  }

  String _targetType() {
    if (_recipient == 'section') return 'section';
    if (_recipient == 'individual') return 'student';
    return 'all';
  }

  String? _targetValue() {
    if (_recipient == 'section') return _selectedSection;
    if (_recipient == 'individual') return _selectedStudentUid;
    return null;
  }

  String _postType() {
    if (_activeTab == 'reminders') return 'reminder';
    if (_activeTab == 'question') return 'question';
    return 'quote';
  }

  String _buildMessage() {
    if (_activeTab == 'quote') {
      final quote = _quoteController.text.trim();
      final extra = _additionalMessageController.text.trim();
      if (extra.isEmpty) return quote;
      return '$quote\n\n$extra';
    }

    if (_activeTab == 'reminders') {
      final msg = _reminderMessageController.text.trim();
      if (!_isRecurring) return msg;
      final schedule =
          'Recurring: ${_frequency.toUpperCase()} • ${_selectedDays.join(', ')} • ${_reminderTime.format(context)}';
      return '$msg\n\n$schedule';
    }

    final lines = <String>[
      _questionText.trim(),
      '',
      'Type: $_questionType',
      'Require answer: ${_requireAnswer ? 'Yes' : 'No'}',
      'Anonymous: ${_anonymous ? 'Yes' : 'No'}',
      'Show results: ${_showResults ? 'Yes' : 'No'}',
    ];

    if (_questionType == 'Multiple choice') {
      final validOptions = _options
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty);
      if (validOptions.isNotEmpty) {
        lines.add('Options:');
        for (final option in validOptions) {
          lines.add('- $option');
        }
        if (_correctAnswer != null && _correctAnswer!.trim().isNotEmpty) {
          lines.add('Correct Answer: ${_correctAnswer!.trim()}');
        }
      }
    }

    return lines.join('\n');
  }

  String? _validate() {
    if (_recipient == 'individual' && _selectedStudentUid == null) {
      return 'Please select a student.';
    }

    if (_activeTab == 'quote' && _quoteController.text.trim().isEmpty) {
      return 'Please enter a quote.';
    }

    if (_activeTab == 'reminders') {
      if (_reminderType.isEmpty) {
        return 'Please select reminder type.';
      }
      if (_reminderMessageController.text.trim().isEmpty) {
        return 'Please enter reminder message.';
      }
      if (_isRecurring && _selectedDays.isEmpty) {
        return 'Please pick at least one day for recurring reminder.';
      }
    }

    if (_activeTab == 'question') {
      if (_questionType.isEmpty) return 'Please select question type.';
      if (_questionText.trim().isEmpty) return 'Please enter your question.';
      if (_questionType == 'Multiple choice') {
        final valid = _options.where((e) => e.trim().isNotEmpty).length;
        if (valid < 2) return 'Please provide at least 2 answer options.';
        if (_correctAnswer == null || _correctAnswer!.trim().isEmpty) {
          return 'Please select the correct answer.';
        }
      }
    }

    return null;
  }

  Future<void> _send() async {
    final error = _validate();
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    setState(() => _isSending = true);
    try {
      await _notifRepo.saveTeacherPost(
        teacherName: _teacherName,
        type: _postType(),
        targetType: _targetType(),
        targetValue: _targetValue(),
        message: _buildMessage(),
      );

      if (!mounted) return;
      setState(() {
        if (_activeTab == 'quote') {
          _quoteText = '';
          _quoteController.clear();
          _additionalMessageController.clear();
          _templatesExpanded = false;
        }

        if (_activeTab == 'reminders') {
          _reminderType = '';
          _reminderMessage = '';
          _reminderMessageController.clear();
        }

        if (_activeTab == 'question') {
          _questionType = '';
          _questionText = '';
          _options = ['', ''];
          _correctAnswer = null;
          _requireAnswer = false;
          _anonymous = false;
          _showResults = false;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message sent to ${_recipientText()}!')),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _preview() async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Message Preview'),
          content: SingleChildScrollView(
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _buildMessage(),
                style: const TextStyle(height: 1.45),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close Preview'),
            ),
          ],
        );
      },
    );
  }

  InputDecoration _field(String hint) {
    return InputDecoration(
      hintText: hint,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 2),
      ),
    );
  }

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 8,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _recipientRadio(String label, String value) {
    final selected = _recipient == value;
    return InkWell(
      onTap: () {
        setState(() {
          _recipient = value;
          if (value != 'section') _selectedSection = 'A';
          if (value != 'individual') _selectedStudentUid = null;
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? const Color(0xFFB45309)
                      : const Color(0xFF9CA3AF),
                  width: 2,
                ),
              ),
              child: Center(
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? const Color(0xFFB45309)
                        : Colors.transparent,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(label, style: const TextStyle(color: Color(0xFF374151))),
          ],
        ),
      ),
    );
  }

  Widget _tabButton(String value, String label) {
    final active = _activeTab == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active
                    ? const Color(0xFFB45309)
                    : const Color(0xFFE5E7EB),
                width: active ? 2 : 1,
              ),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: active ? const Color(0xFFB45309) : const Color(0xFF6B7280),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  Expanded(
                    child: Text(
                      _title(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _isSending ? null : _send,
                    child: _isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'Send',
                            style: TextStyle(
                              color: Color(0xFFB45309),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ],
              ),
            ),
            Container(
              color: Colors.white,
              child: Row(
                children: [
                  _tabButton('quote', 'Quote'),
                  _tabButton('reminders', 'Reminders'),
                  _tabButton('question', 'Question'),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  children: [
                    _card(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Send to:',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB45309),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _recipientRadio('All Students', 'all'),
                          _recipientRadio('Specific Section', 'section'),
                          if (_recipient == 'section')
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 32,
                                top: 8,
                                bottom: 8,
                              ),
                              child: DropdownButtonFormField<String>(
                                initialValue: _selectedSection,
                                isExpanded: true,
                                items: _sections
                                    .map(
                                      (section) => DropdownMenuItem(
                                        value: section,
                                        child: Text('Section $section'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() => _selectedSection = value);
                                },
                                decoration: _field('Select section...'),
                              ),
                            ),
                          _recipientRadio('Individual Student', 'individual'),
                          if (_recipient == 'individual')
                            Padding(
                              padding: const EdgeInsets.only(left: 32, top: 8),
                              child: DropdownButtonFormField<String>(
                                initialValue: _selectedStudentUid,
                                isExpanded: true,
                                menuMaxHeight: 320,
                                items: _students
                                    .map(
                                      (student) => DropdownMenuItem(
                                        value: student.uid,
                                        child: Text(student.name),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  setState(() => _selectedStudentUid = value);
                                },
                                decoration: _field('Select student...'),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (_activeTab == 'quote') ...[
                      _card(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Quote for the day',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFB45309),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _quoteController,
                              maxLines: 6,
                              maxLength: 280,
                              decoration: _field('Enter Quote'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _card(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Additional Message (Optional)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFB45309),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _additionalMessageController,
                              maxLines: 4,
                              maxLength: 500,
                              decoration: _field(
                                'Add context or encouragement...',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _card(
                        Column(
                          children: [
                            InkWell(
                              onTap: () => setState(
                                () => _templatesExpanded = !_templatesExpanded,
                              ),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Use a Template',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    _templatesExpanded
                                        ? Icons.keyboard_arrow_up
                                        : Icons.keyboard_arrow_down,
                                  ),
                                ],
                              ),
                            ),
                            if (_templatesExpanded) ...[
                              const SizedBox(height: 10),
                              ..._quoteTemplates.map(
                                (template) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: InkWell(
                                    onTap: () => setState(() {
                                      _quoteText = template;
                                      _quoteController.text = template;
                                      _templatesExpanded = false;
                                    }),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFFBEB),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(template),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _preview,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                            color: Color(0xFFB45309),
                            width: 2,
                          ),
                          foregroundColor: const Color(0xFFB45309),
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        child: const Text('Preview Message'),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: _isSending ? null : _send,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFB45309),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        child: Text('Send to ${_recipientText()}'),
                      ),
                    ],

                    if (_activeTab == 'reminders') ...[
                      _card(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Reminder Type',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFB45309),
                              ),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              initialValue: _reminderType.isEmpty
                                  ? null
                                  : _reminderType,
                              items: const [
                                DropdownMenuItem(
                                  value: 'breakfast',
                                  child: Text('Log your breakfast'),
                                ),
                                DropdownMenuItem(
                                  value: 'lunch',
                                  child: Text('Log your lunch'),
                                ),
                                DropdownMenuItem(
                                  value: 'water',
                                  child: Text('Drink water'),
                                ),
                                DropdownMenuItem(
                                  value: 'meals',
                                  child: Text("Complete today's meals"),
                                ),
                                DropdownMenuItem(
                                  value: 'quiz',
                                  child: Text("Take this week's quiz"),
                                ),
                                DropdownMenuItem(
                                  value: 'custom',
                                  child: Text('Custom message'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() {
                                  _reminderType = value;
                                  _reminderMessage =
                                      _reminderTypes[value] ?? '';
                                  _reminderMessageController.text =
                                      _reminderMessage;
                                });
                              },
                              decoration: _field('Select reminder type'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_reminderType.isNotEmpty)
                        _card(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Message',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _reminderMessageController,
                                maxLines: 4,
                                decoration: _field('Enter reminder message...'),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      _card(
                        Column(
                          children: [
                            CheckboxListTile(
                              value: _isRecurring,
                              onChanged: (value) {
                                setState(() => _isRecurring = value ?? false);
                              },
                              title: const Text(
                                'Make this a recurring reminder',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              contentPadding: EdgeInsets.zero,
                              activeColor: const Color(0xFFB45309),
                            ),
                            if (_isRecurring) ...[
                              DropdownButtonFormField<String>(
                                initialValue: _frequency,
                                items: const [
                                  DropdownMenuItem(
                                    value: 'daily',
                                    child: Text('Daily'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'weekly',
                                    child: Text('Weekly'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'custom',
                                    child: Text('Custom'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() => _frequency = value);
                                },
                                decoration: _field('Frequency'),
                              ),
                              const SizedBox(height: 8),
                              ListTile(
                                shape: RoundedRectangleBorder(
                                  side: const BorderSide(
                                    color: Color(0xFFD1D5DB),
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                title: const Text('Time'),
                                subtitle: Text(_reminderTime.format(context)),
                                trailing: const Icon(Icons.access_time),
                                onTap: _pickReminderTime,
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _days
                                      .map(
                                        (day) => ChoiceChip(
                                          label: Text(day),
                                          selected: _selectedDays.contains(day),
                                          onSelected: (_) => _toggleDay(day),
                                          selectedColor: const Color(
                                            0xFFB45309,
                                          ),
                                          labelStyle: TextStyle(
                                            color: _selectedDays.contains(day)
                                                ? Colors.white
                                                : const Color(0xFF374151),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _isSending ? null : _send,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFB45309),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        child: Text('Send to ${_recipientText()}'),
                      ),
                    ],

                    if (_activeTab == 'question') ...[
                      _card(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Question Type',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFB45309),
                              ),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              initialValue: _questionType.isEmpty
                                  ? null
                                  : _questionType,
                              items: _questionTypes
                                  .map(
                                    (type) => DropdownMenuItem(
                                      value: type,
                                      child: Text(type),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() {
                                  _questionType = value;
                                  if (_questionType != 'Multiple choice') {
                                    _correctAnswer = null;
                                  }
                                });
                              },
                              decoration: _field('Select question type'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_questionType.isNotEmpty)
                        _card(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Your Question',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                initialValue: _questionText,
                                maxLines: 3,
                                onChanged: (value) => _questionText = value,
                                decoration: _field('Enter your question'),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      if (_questionType == 'Multiple choice')
                        _card(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Answer Options',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...List.generate(_options.length, (index) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          initialValue: _options[index],
                                          onChanged: (value) {
                                            setState(() {
                                              final previous = _options[index];
                                              _options[index] = value;
                                              if (_correctAnswer == previous &&
                                                  value.trim().isNotEmpty) {
                                                _correctAnswer = value;
                                              }
                                            });
                                          },
                                          decoration: _field(
                                            'Option ${index + 1}',
                                          ),
                                        ),
                                      ),
                                      if (_options.length > 2)
                                        IconButton(
                                          onPressed: () => _removeOption(index),
                                          icon: const Icon(
                                            Icons.close,
                                            color: Colors.red,
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              }),
                              if (_options.length < 4)
                                TextButton.icon(
                                  onPressed: _addOption,
                                  icon: const Icon(Icons.add),
                                  label: const Text('Add Option'),
                                ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                initialValue: _correctAnswer,
                                isExpanded: true,
                                items: _options
                                    .map((option) => option.trim())
                                    .where((option) => option.isNotEmpty)
                                    .map(
                                      (option) => DropdownMenuItem(
                                        value: option,
                                        child: Text(option),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  setState(() => _correctAnswer = value);
                                },
                                decoration: _field('Select correct answer'),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      if (_questionType.isNotEmpty)
                        _card(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Settings',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                              const SizedBox(height: 8),
                              CheckboxListTile(
                                value: _requireAnswer,
                                onChanged: (value) {
                                  setState(
                                    () => _requireAnswer = value ?? false,
                                  );
                                },
                                title: const Text(
                                  'Require all students to answer',
                                ),
                                contentPadding: EdgeInsets.zero,
                                activeColor: const Color(0xFFB45309),
                              ),
                              CheckboxListTile(
                                value: _anonymous,
                                onChanged: (value) {
                                  setState(() => _anonymous = value ?? false);
                                },
                                title: const Text('Make responses anonymous'),
                                contentPadding: EdgeInsets.zero,
                                activeColor: const Color(0xFFB45309),
                              ),
                              CheckboxListTile(
                                value: _showResults,
                                onChanged: (value) {
                                  setState(() => _showResults = value ?? false);
                                },
                                title: const Text(
                                  'Show results to students after answering',
                                ),
                                contentPadding: EdgeInsets.zero,
                                activeColor: const Color(0xFFB45309),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _isSending ? null : _send,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFB45309),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        child: Text('Send to ${_recipientText()}'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
