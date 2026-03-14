import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/app_top_bar.dart';
import '../../../data/models/article.dart';

class ArticleDetailPage extends StatelessWidget {
  final Article article;

  const ArticleDetailPage({super.key, required this.article});

  List<MapEntry<String, String>> _sourceLinksFromContent(String content) {
    final markerIndex = content.indexOf('Sources:');
    final section = markerIndex == -1
        ? content
        : content.substring(markerIndex + 'Sources:'.length);
    final lines = section
        .split('\n')
        .map((line) => line.replaceFirst(RegExp(r'^\s*[-*]\s*'), '').trim())
        .where((line) => line.isNotEmpty)
        .toList();

    final links = <MapEntry<String, String>>[];
    final seen = <String>{};

    void addLink(String label, String url) {
      if (seen.add(label)) {
        links.add(MapEntry(label, url));
      }
    }

    for (final line in lines) {
      final lower = line.toLowerCase();
      if (lower.contains('world health organization') ||
          RegExp(r'\bwho\b').hasMatch(lower)) {
        addLink(
          'WHO',
          'https://www.who.int/news-room/fact-sheets/detail/healthy-diet',
        );
      } else if (lower.contains('and s for disease control') ||
          RegExp(r'\bcdc\b').hasMatch(lower)) {
        addLink('CDC', 'https://www.cdc.gov/nutrition/index.html');
      } else if (lower.contains('food and drug administration') ||
          RegExp(r'\bfda\b').hasMatch(lower)) {
        addLink('FDA', 'https://www.fda.gov/food/nutrition-facts-label');
      } else if (lower.contains('american heart association')) {
        addLink(
          'AHA',
          'https://www.heart.org/en/healthy-living/healthy-eating/eat-smart/sugar',
        );
      } else if (lower.contains('american academy of pediatrics')) {
        addLink('AAP', 'https://www.aap.org/');
      } else if (lower.contains('american academy of sleep medicine')) {
        addLink(
          'AASM',
          'https://aasm.org/resources/factsheets/sleepdurationrecommendations.pdf',
        );
      } else if (lower.contains('harvard')) {
        addLink(
          'Harvard T.H. Chan',
          'https://www.hsph.harvard.edu/nutritionsource/healthy-eating-plate/',
        );
      } else if (lower.contains('academy of nutrition and dietetics')) {
        addLink('AND', 'https://www.eatright.org/');
      }
    }

    return links;
  }

  Future<void> _openLink(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open source link.')),
      );
    }
  }

  Widget _content(BuildContext context) {
    final sourceLinks = _sourceLinksFromContent(article.content);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          // Title
          Text(
            article.title.isNotEmpty ? article.title : 'Untitled',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF7A3F1A),
            ),
          ),
          const SizedBox(height: 16),
          // Description
          if (article.description.isNotEmpty) ...[
            Text(
              article.description,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 16),
          ],
          // Content
          Text(
            article.content.isNotEmpty
                ? article.content
                : 'No content available.',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              color: Colors.black54,
              height: 1.6,
            ),
          ),
          if (sourceLinks.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'Read Sources Online',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF2E7D32),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: sourceLinks.map((entry) {
                return ActionChip(
                  avatar: const Icon(Icons.open_in_new, size: 16),
                  label: Text(entry.key),
                  onPressed: () => _openLink(context, entry.value),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppTopBar(
      title: article.title.isNotEmpty ? article.title : 'Article',
    );

    return Scaffold(appBar: appBar, body: _content(context));
  }
}
