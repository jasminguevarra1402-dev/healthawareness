import 'package:flutter/material.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../core/widgets/base_scaffold.dart';
import '../../controllers/bottom_nav_controller.dart';
import '../../../data/models/article.dart';
import '../../../data/repositories/article_repository.dart';

class LearnPage extends StatefulWidget {
  final BottomNavController? bottomNavController;

  const LearnPage({super.key, this.bottomNavController});

  @override
  State<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends State<LearnPage> {
  final ArticleRepository _articleRepo = ArticleRepository();
  List<Article> _articles = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadArticles();
  }

  Future<void> _loadArticles() async {
    try {
      final articles = await _articleRepo.getArticles();
      final displayArticles = articles.isNotEmpty
          ? articles
          : _fallbackArticles();
      setState(() {
        _articles = displayArticles;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _articles = _fallbackArticles();
        _isLoading = false;
      });
      // Handle error - maybe show cached articles or error message
    }
  }

  List<Article> _fallbackArticles() {
    return ArticleRepository.defaultOfflineArticles();
  }

  Widget _buildLearnCard({
    required IconData icon,
    required Color iconBgColor,
    required String title,
    required String description,
    required String sourcePreview,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: iconBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFA5D6A7)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_outlined,
                          size: 14,
                          color: Color(0xFF2E7D32),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Reviewed from trusted health sources',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2E7D32),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sourcePreview,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF5F6B73),
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_articles.isEmpty) {
      return const Center(child: Text('No articles available'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: _articles.map((article) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _buildLearnCard(
              icon: _getIconFromName(article.iconName),
              iconBgColor: Color(
                int.parse(article.iconColor.replaceFirst('#', '0xFF')),
              ),
              title: article.title,
              description: article.description,
              sourcePreview: _sourcePreviewFromContent(article.content),
              onTap: () {
                // Navigate to article detail
                Navigator.of(context).pushNamed('/article', arguments: article);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  IconData _getIconFromName(String iconName) {
    // Simple mapping - in a real app, you might have a more comprehensive map
    switch (iconName) {
      case 'favorite_outline':
        return Icons.favorite_outline;
      case 'cookie_outlined':
        return Icons.cookie_outlined;
      case 'coffee_outlined':
        return Icons.coffee_outlined;
      default:
        return Icons.article;
    }
  }

  String _sourcePreviewFromContent(String content) {
    final marker = 'Sources:';
    final markerIndex = content.indexOf(marker);
    if (markerIndex == -1) {
      return 'Sources: WHO, CDC, and other trusted health organizations';
    }

    final section = content.substring(markerIndex + marker.length);
    final lines = section
        .split('\n')
        .map((line) => line.replaceFirst(RegExp(r'^\s*[-*]\s*'), '').trim())
        .where((line) => line.isNotEmpty)
        .toList();

    final labels = <String>[];
    final seen = <String>{};

    for (final line in lines) {
      final lower = line.toLowerCase();
      String? label;

      if (lower.contains('world health organization') ||
          RegExp(r'\bwho\b').hasMatch(lower)) {
        label = 'WHO';
      } else if (lower.contains('centers for disease control') ||
          RegExp(r'\bcdc\b').hasMatch(lower)) {
        label = 'CDC';
      } else if (lower.contains('food and drug administration') ||
          RegExp(r'\bfda\b').hasMatch(lower)) {
        label = 'FDA';
      } else if (lower.contains('american heart association')) {
        label = 'AHA';
      } else if (lower.contains('american academy of pediatrics')) {
        label = 'AAP';
      } else if (lower.contains('american academy of sleep medicine')) {
        label = 'AASM';
      } else if (lower.contains('harvard')) {
        label = 'Harvard T.H. Chan';
      } else {
        label = line;
      }

      if (seen.add(label)) {
        labels.add(label);
      }

      if (labels.length == 3) break;
    }

    if (labels.isEmpty) {
      return 'Sources: WHO, CDC, and other trusted health organizations';
    }

    return 'Sources: ${labels.join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppTopBar(
      title: 'Learn Hub',
      controller: widget.bottomNavController,
      showNotification: false,
    );
    if (widget.bottomNavController != null) {
      return BaseScaffold(
        controller: widget.bottomNavController!,
        appBar: appBar,
        body: _content(context),
        showBottomNav: false,
      );
    }

    return Scaffold(appBar: appBar, body: _content(context));
  }
}
