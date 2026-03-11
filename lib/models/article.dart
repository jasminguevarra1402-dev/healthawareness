class Article {
  final String? id;
  final String title;
  final String description;
  final String content;
  final String iconName;
  final String iconColor;
  final int order;
  final bool isSynced;

  Article({
    this.id,
    required this.title,
    required this.description,
    required this.content,
    required this.iconName,
    required this.iconColor,
    required this.order,
    this.isSynced = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'content': content,
      'iconName': iconName,
      'iconColor': iconColor,
      'articleOrder': order,
      'isSynced': isSynced ? 1 : 0,
    };
  }

  factory Article.fromMap(Map<String, dynamic> map) {
    return Article(
      id: map['id'] as String?,
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      content: map['content'] as String? ?? '',
      iconName: map['iconName'] as String? ?? 'article',
      iconColor: map['iconColor'] as String? ?? '#FF0000',
      order: map['articleOrder'] as int? ?? 0,
      isSynced: map['isSynced'] == 1,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'description': description,
      'content': content,
      'iconName': iconName,
      'iconColor': iconColor,
      'order': order,
    };
  }

  factory Article.fromFirestore(String id, Map<String, dynamic> data) {
    return Article(
      id: id,
      title: data['title'],
      description: data['description'],
      content: data['content'],
      iconName: data['iconName'],
      iconColor: data['iconColor'],
      order: data['order'],
      isSynced: true,
    );
  }
}
