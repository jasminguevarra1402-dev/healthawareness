import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../controllers/auth_controller.dart';
import '../../../data/models/user.dart';

class HomePage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const HomePage({super.key, this.bottomNavController});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Future<AppUser?> _currentUserFuture;

  @override
  void initState() {
    super.initState();
    final auth = Provider.of<AuthController>(context, listen: false);
    _currentUserFuture = auth.currentUser;
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppTopBar(
      title: 'NutriTrack HS',
      showBack: false,
      controller: widget.bottomNavController,
    );

    final body = SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting
          FutureBuilder<AppUser?>(
            future: _currentUserFuture,
            builder: (context, snapshot) {
              final name = snapshot.data?.name.trim();
              final displayName = (name != null && name.isNotEmpty)
                  ? name
                  : 'Student';

              return Text(
                'Hi, $displayName!',
                style: const TextStyle(fontFamily: 'Pacifico', fontSize: 30),
              );
            },
          ),

          const SizedBox(height: 20),

          // Wellness Score Card
          SizedBox(
            width: double.infinity,
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text(
                      'Your Wellness Score',
                      style: TextStyle(
                        fontFamily: 'Pacifico',
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 140,
                          height: 140,
                          child: CircularProgressIndicator(
                            value: 0.9,
                            strokeWidth: 12,
                            backgroundColor: Colors.grey.shade200,
                            color: Colors.brown.shade700,
                          ),
                        ),
                        Column(
                          children: const [
                            Text(
                              '9',
                              style: TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                            Text('Health Pts', style: TextStyle(fontSize: 14)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Keep up the great work!',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Article Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.brown.shade700,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'The Surprising Ways You Can',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ever wonder how everyday habits might be making you vulnerable to illness?',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 10,
                    ),
                  ),
                  onPressed: () {},
                  child: const Text('Explore the Risks'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Daily Tasks
          const Text(
            'Daily Tasks & Reminders',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          const _SwipableTaskCards(),

          const SizedBox(height: 24),

          // Quick Links
          const Text(
            'Quick Links',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          Row(
            children: const [
              Expanded(
                child: _QuickLink(
                  icon: Icons.restaurant,
                  label: 'Log Meal',
                  backgroundColor: Color(0xFF546E7A),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _QuickLink(
                  icon: Icons.menu_book,
                  label: 'Learn Hub',
                  backgroundColor: Color(0xFF546E7A),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: const [
              Expanded(
                child: _QuickLink(
                  icon: Icons.quiz,
                  label: 'Take Quiz',
                  backgroundColor: Color(0xFF546E7A),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: _QuickLink(
                  icon: Icons.trending_up,
                  label: 'View Progress',
                  backgroundColor: Color(0xFF546E7A),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: const [
              Expanded(
                child: _QuickLink(
                  icon: Icons.info,
                  label: 'About App',
                  backgroundColor: Color(0xFF424242),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),
        ],
      ),
    );

    if (widget.bottomNavController != null) {
      return BaseScaffold(
        controller: widget.bottomNavController!,
        appBar: appBar,
        body: body,
        showBottomNav: false,
      );
    }

    return Scaffold(appBar: appBar, body: body);
  }
}

class _SwipableTaskCards extends StatefulWidget {
  const _SwipableTaskCards();

  @override
  State<_SwipableTaskCards> createState() => _SwipableTaskCardsState();
}

class _SwipableTaskCardsState extends State<_SwipableTaskCards> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<List<Map<String, dynamic>>> _taskPages = [
    [
      {
        'title': 'Complete Quiz',
        'subtitle': 'Pending',
        'color': Color(0xFFFFF59D),
        'statusColor': Color(0xFFFFF59D),
        'icon': Icons.psychology,
        'iconColor': Colors.pink,
      },
      {
        'title': 'Log Meal',
        'subtitle': 'Achieved',
        'color': Color(0xFF80DEEA),
        'statusColor': Color(0xFF80DEEA),
        'icon': Icons.restaurant,
        'iconColor': Colors.blue,
      },
    ],
    [
      {
        'title': 'Water Intake',
        'subtitle': 'In Progress',
        'color': Color(0xFFB39DDB),
        'statusColor': Color(0xFFB39DDB),
        'icon': Icons.water_drop,
        'iconColor': Colors.deepPurple,
      },
      {
        'title': 'Exercise',
        'subtitle': 'Pending',
        'color': Color(0xFFFFAB91),
        'statusColor': Color(0xFFFFAB91),
        'icon': Icons.fitness_center,
        'iconColor': Colors.deepOrange,
      },
    ],
    [
      {
        'title': 'Sleep Tracker',
        'subtitle': 'Achieved',
        'color': Color(0xFFA5D6A7),
        'statusColor': Color(0xFFA5D6A7),
        'icon': Icons.bedtime,
        'iconColor': Colors.green,
      },
      {
        'title': 'Meditation',
        'subtitle': 'Pending',
        'color': Color(0xFFCE93D8),
        'statusColor': Color(0xFFCE93D8),
        'icon': Icons.self_improvement,
        'iconColor': Colors.purple,
      },
    ],
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 180,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemCount: _taskPages.length,
            itemBuilder: (context, pageIndex) {
              final tasks = _taskPages[pageIndex];
              return Row(
                children: [
                  Expanded(
                    child: _TaskCard(
                      title: tasks[0]['title'],
                      subtitle: tasks[0]['subtitle'],
                      color: tasks[0]['color'],
                      statusColor: tasks[0]['statusColor'],
                      icon: tasks[0]['icon'],
                      iconColor: tasks[0]['iconColor'],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _TaskCard(
                      title: tasks[1]['title'],
                      subtitle: tasks[1]['subtitle'],
                      color: tasks[1]['color'],
                      statusColor: tasks[1]['statusColor'],
                      icon: tasks[1]['icon'],
                      iconColor: tasks[1]['iconColor'],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _taskPages.length,
            (index) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: _currentPage == index ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: _currentPage == index
                    ? Colors.brown.shade700
                    : Colors.brown.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final Color statusColor;
  final IconData icon;
  final Color iconColor;

  const _TaskCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.statusColor,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              backgroundColor: color,
              radius: 30,
              child: Icon(icon, color: iconColor, size: 30),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickLink extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color backgroundColor;

  const _QuickLink({
    required this.icon,
    required this.label,
    this.backgroundColor = const Color(0xFF546E7A),
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                backgroundColor: backgroundColor,
                radius: 28,
                child: Icon(icon, color: Colors.white, size: 26),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
