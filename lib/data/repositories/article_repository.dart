import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/article.dart';
import '../datasources/sqlite/database_helper.dart';

class ArticleRepository {
  final FirebaseFirestore _db;
  final DatabaseHelper _dbHelper;

  ArticleRepository({FirebaseFirestore? db, DatabaseHelper? dbHelper})
    : _db = db ?? FirebaseFirestore.instance,
      _dbHelper = dbHelper ?? DatabaseHelper();

  // Fetch articles from Firestore
  Future<List<Article>> fetchArticlesFromFirestore() async {
    final snapshot = await _db.collection('articles').orderBy('order').get();
    return snapshot.docs.map((doc) {
      return Article.fromFirestore(doc.id, doc.data());
    }).toList();
  }

  // Get articles (from cache first, then Firestore if online)
  Future<List<Article>> getArticles({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      // Try to get from cache first
      final cachedArticles = await _dbHelper.getArticles();
      if (cachedArticles.isNotEmpty) {
        final mergedCached = _mergeWithDefaultArticles(cachedArticles);
        await _cacheMissingDefaults(mergedCached);
        return mergedCached;
      }
    }

    // Fetch from Firestore and cache
    try {
      final articles = await fetchArticlesFromFirestore();
      final mergedArticles = _mergeWithDefaultArticles(articles);
      await _dbHelper.syncArticlesFromFirestore(mergedArticles);
      return mergedArticles;
    } catch (e) {
      // If offline and no cache, return empty or throw
      if (!forceRefresh) {
        final cached = await _dbHelper.getArticles();
        if (cached.isNotEmpty) {
          final mergedCached = _mergeWithDefaultArticles(cached);
          await _cacheMissingDefaults(mergedCached);
          return mergedCached;
        }
        final defaults = _defaultArticles();
        await _cacheMissingDefaults(defaults);
        return defaults;
      }
      rethrow;
    }
  }

  // Get single article
  Future<Article?> getArticle(String id) async {
    // Try cache first
    final cached = await _dbHelper.getArticle(id);
    if (cached != null) return cached;

    // Fetch from Firestore
    try {
      final doc = await _db.collection('articles').doc(id).get();
      if (!doc.exists) return null;
      final article = Article.fromFirestore(doc.id, doc.data()!);
      await _dbHelper.saveArticle(article);
      return article;
    } catch (e) {
      return null; // Offline
    }
  }

  // Sync articles when coming back online
  Future<void> syncArticles() async {
    try {
      final articles = await fetchArticlesFromFirestore();
      final mergedArticles = _mergeWithDefaultArticles(articles);
      await _dbHelper.syncArticlesFromFirestore(mergedArticles);
    } catch (e) {
      // Ignore if offline
    }
  }

  // Clear cache
  Future<void> clearCache() async {
    await _dbHelper.clearAllArticles();
  }

  static List<Article> defaultOfflineArticles() {
    return [
      Article(
        id: 'offline_balanced_meals_article',
        title: 'Build a Healthy Plate for School Energy',
        description:
            'A practical guide to planning balanced meals that improve focus and stamina.',
        content:
            'A healthy plate helps high school students stay alert in class and recover better after activities. Use this simple pattern for most meals:\n\n- Half plate: vegetables and fruits\n- One quarter: whole grains (brown rice, oats, whole wheat bread)\n- One quarter: protein (fish, egg, beans, tofu, lean chicken)\n- Drink: water as your main beverage\n\nHelpful daily choices:\n- Add at least one fruit and one vegetable each day\n- Choose grilled, boiled, or steamed foods more often than fried foods\n- Pick high-fiber carbs for longer-lasting energy\n\nWhy this works:\n- Balanced meals support growth during adolescence\n- Fiber and protein can improve fullness and reduce overeating\n- Good hydration supports concentration and physical performance\n\nSources:\n- World Health Organization (WHO), Healthy diet guidance\n- U.S. CDC, Healthy Eating for Teens\n- Harvard T.H. Chan School of Public Health, Healthy Eating Plate',
        iconName: 'favorite_outline',
        iconColor: '#4CAF50',
        order: 0,
      ),
      Article(
        id: 'offline_salt_sugar_drinks_article',
        title: 'Salt, Sugar, and Soft Drinks: What Too Much Does',
        description:
            'Understand the real health effects of excess sodium and sugary beverages.',
        content:
            'Too much salt (sodium) and added sugar over time can harm health, even during teenage years. Soft drinks often contain high added sugar and acids that may damage teeth.\n\nKey facts:\n- WHO recommends less than 2,000 mg sodium per day (about 5 g salt) for adults; lower sodium intake is beneficial for blood pressure.\n- WHO recommends limiting free sugars to less than 10% of daily energy intake, with additional benefits below 5%.\n- Frequent sugar-sweetened beverages are linked with weight gain and metabolic risk.\n\nPossible effects of frequent excess intake:\n- Energy spikes and crashes, reduced focus\n- Higher long-term risk of high blood pressure and heart disease\n- Increased risk of tooth decay\n\nBetter swaps for students:\n- Water or unsweetened drinks instead of soda\n- Fruit instead of candy or pastries for most snacks\n- Lower-sodium meal options when possible\n\nSources:\n- World Health Organization (WHO): Sodium and free sugars recommendations\n- U.S. CDC: About added sugars and sugar-sweetened beverages\n- American Heart Association: Sugar drinks and cardiometabolic risk',
        iconName: 'coffee_outlined',
        iconColor: '#F57C00',
        order: 1,
      ),
      Article(
        id: 'offline_smart_school_snacking_article',
        title: 'Smart School Snacks: Eat This More Often',
        description:
            'Snack choices that support brain function, mood, and healthy growth.',
        content:
            'Snacks can help students maintain energy between classes when chosen wisely. Aim for snacks with fiber, protein, and lower added sugar.\n\nSmart snack ideas:\n- Boiled egg plus fruit\n- Plain yogurt with fruit\n- Peanut butter sandwich on whole grain bread\n- Roasted nuts in small portions\n\nLimit these frequent choices:\n- Sugary drinks and energy drinks\n- Deep-fried snacks every day\n- Large pastries, candies, and heavily salted chips\n\nQuick label check:\n- Lower added sugar is better\n- Lower sodium is better\n- Choose products with fiber and protein when possible\n\nSources:\n- U.S. FDA: Nutrition Facts label guide\n- U.S. CDC: Healthy snack and teen nutrition guidance\n- Academy of Nutrition and Dietetics: Smart snacking principles',
        iconName: 'cookie_outlined',
        iconColor: '#FF7043',
        order: 2,
      ),
      Article(
        id: 'offline_sleep_health_article',
        title: 'Sleep and Health for Teen Students',
        description:
            'How enough sleep improves memory, mood, and academic performance.',
        content:
            'Sleep is a core part of health. Most teenagers need 8 to 10 hours of sleep per night for best function.\n\nWhy sleep matters in high school:\n- Better memory consolidation for studying\n- Improved mood and stress control\n- Better reaction time and sports performance\n\nSleep habits that help:\n- Keep a regular sleep-wake schedule\n- Avoid caffeine and energy drinks late in the day\n- Reduce screen use before bedtime\n\nSources:\n- U.S. CDC: Teen sleep recommendations\n- American Academy of Sleep Medicine: Sleep duration for children and teens\n- American Academy of Pediatrics: Adolescent sleep health',
        iconName: 'article',
        iconColor: '#3F8CFF',
        order: 3,
      ),
      Article(
        id: 'offline_physical_activity_article',
        title: 'Daily Movement and Exercise for Teens',
        description:
            'Practical ways to meet activity targets and protect long-term health.',
        content:
            'Regular movement supports heart health, bone strength, and mental well-being.\n\nGlobal guidance for ages 5 to 17:\n- Average at least 60 minutes per day of moderate to vigorous physical activity\n- Include vigorous activity and muscle- and bone-strengthening activity at least 3 days per week\n\nStudent-friendly examples:\n- Brisk walking or cycling to school when safe\n- Sports, dance, jump rope, bodyweight exercises\n- Study breaks with short movement sessions\n\nSources:\n- World Health Organization (WHO): Physical activity guidelines for children and adolescents\n- U.S. CDC: Physical activity for school-aged youth',
        iconName: 'article',
        iconColor: '#009688',
        order: 4,
      ),
    ];
  }

  List<Article> _defaultArticles() {
    return defaultOfflineArticles();
  }

  List<Article> _mergeWithDefaultArticles(List<Article> incoming) {
    final byId = <String, Article>{};

    for (final article in _defaultArticles()) {
      final id = article.id;
      if (id != null) {
        byId[id] = article;
      }
    }

    for (final article in incoming) {
      final id = article.id;
      if (id != null) {
        byId[id] = article;
      }
    }

    final merged = byId.values.toList();
    merged.sort((a, b) => a.order.compareTo(b.order));
    return merged;
  }

  Future<void> _cacheMissingDefaults(List<Article> articles) async {
    for (final article in articles) {
      await _dbHelper.saveArticle(article);
    }
  }
}
