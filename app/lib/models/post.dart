/// 文章领域模型。
///
/// 这层的职责只有一个：把「不可信的外部 JSON」变成「可信的强类型对象」。
/// 解析失败一律抛 [FormatException]，由 data 层转成用户能看懂的错误；
/// 绝不让 null / 类型错误顺着调用栈漏进 UI。
library;

class Category {
  const Category({required this.name, required this.slug});

  final String name;
  final String slug;

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      name: json['name'] as String? ?? '未分类',
      slug: json['slug'] as String? ?? 'unknown',
    );
  }
}

class PostSummary {
  const PostSummary({
    required this.id,
    required this.title,
    required this.summary,
    required this.category,
    required this.coverUrl,
    required this.readingMinutes,
    required this.publishedAt,
    required this.tags,
  });

  final int id;
  final String title;
  final String summary;
  final Category category;
  final String coverUrl;
  final int readingMinutes;
  final DateTime publishedAt;

  /// 标签，文章页按它筛选；后端与离线数据都有这个字段。
  final List<String> tags;

  factory PostSummary.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! int) {
      throw const FormatException('文章缺少整型 id');
    }
    return PostSummary(
      id: id,
      title: json['title'] as String? ?? '(无标题)',
      summary: json['summary'] as String? ?? '',
      category: json['category'] is Map<String, dynamic>
          ? Category.fromJson(json['category'] as Map<String, dynamic>)
          : const Category(name: '未分类', slug: 'unknown'),
      coverUrl: json['coverUrl'] as String? ?? '',
      readingMinutes: json['readingMinutes'] as int? ?? 1,
      publishedAt:
          DateTime.tryParse(json['publishedAt'] as String? ?? '') ??
          DateTime.utc(1970),
      tags: (json['tags'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<String>()
          .toList(growable: false),
    );
  }
}

class Post extends PostSummary {
  const Post({
    required super.id,
    required super.title,
    required super.summary,
    required super.category,
    required super.coverUrl,
    required super.readingMinutes,
    required super.publishedAt,
    required super.tags,
    required this.body,
  });

  /// 正文，段落之间用空行分隔（与后端 CHAR(10)+CHAR(10) 拼接一致）。
  final String body;

  List<String> get paragraphs => body
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList(growable: false);

  factory Post.fromJson(Map<String, dynamic> json) {
    final base = PostSummary.fromJson(json);
    return Post(
      id: base.id,
      title: base.title,
      summary: base.summary,
      category: base.category,
      coverUrl: base.coverUrl,
      readingMinutes: base.readingMinutes,
      publishedAt: base.publishedAt,
      tags: base.tags,
      body: json['body'] as String? ?? '',
    );
  }
}

class PostPage {
  const PostPage({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.hasMore,
    this.totalPages,
    this.offline = false,
  });

  final List<PostSummary> items;
  final int total;
  final int page;
  final int pageSize;
  final bool hasMore;

  /// 总页数由后端给；老接口没给就自己算，页面上的页码要用它。
  final int? totalPages;

  /// 这一页数据是不是「断了网、从本地 assets 兜底拿的」。
  final bool offline;

  int get pageCount => totalPages ?? (total <= 0 ? 1 : (total + pageSize - 1) ~/ pageSize);

  PostPage copyWith({bool? offline}) => PostPage(
    items: items,
    total: total,
    page: page,
    pageSize: pageSize,
    hasMore: hasMore,
    totalPages: pageCount,
    offline: offline ?? this.offline,
  );

  factory PostPage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('响应缺少 items 数组');
    }
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(PostSummary.fromJson)
        .toList(growable: false);
    final total = json['total'] as int? ?? items.length;
    final page = json['page'] as int? ?? 1;
    final pageSize = json['pageSize'] as int? ?? items.length;
    return PostPage(
      items: items,
      total: total,
      page: page,
      pageSize: pageSize,
      hasMore: json['hasMore'] as bool? ?? page * pageSize < total,
      totalPages: json['totalPages'] as int?,
    );
  }
}

/// 一个标签和它下面的文章数，用于文章页的标签筛选。
class TagCount {
  const TagCount({required this.name, required this.postCount});

  final String name;
  final int postCount;

  factory TagCount.fromJson(Map<String, dynamic> json) {
    return TagCount(
      name: json['name'] as String? ?? '',
      postCount: json['postCount'] as int? ?? 0,
    );
  }
}
