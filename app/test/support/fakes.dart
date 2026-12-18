import 'dart:async';

import 'package:blog_demo/data/app_exception.dart';
import 'package:blog_demo/data/post_repository.dart';
import 'package:blog_demo/models/post.dart';
import 'package:dio/dio.dart';

PostSummary sampleSummary(
  int id, {
  String title = '示例文章标题',
  String categorySlug = 'performance',
}) {
  return PostSummary(
    id: id,
    title: title,
    summary: '这是第 $id 篇文章的摘要。',
    category: Category(name: '性能优化', slug: categorySlug),
    coverUrl: '',
    readingMinutes: 5,
    publishedAt: DateTime.utc(2026, 10, 19),
    tags: const <String>['性能优化'],
  );
}

Post samplePost(int id, {String title = '示例文章标题'}) {
  final base = sampleSummary(id, title: title);
  return Post(
    id: base.id,
    title: base.title,
    summary: base.summary,
    category: base.category,
    coverUrl: base.coverUrl,
    readingMinutes: base.readingMinutes,
    publishedAt: base.publishedAt,
    tags: base.tags,
    body: '第一段正文。\n\n第二段正文。',
  );
}

class FakePostRepository implements PostRepository {
  FakePostRepository({
    List<PostSummary>? items,
    this.failList = false,
    this.failLike = false,
  }) : items = items ?? <PostSummary>[sampleSummary(1), sampleSummary(2)];

  final List<PostSummary> items;
  bool failList;
  bool failLike;

  /// 不为空时，[like] 会挂起等它完成，用来观察"乐观更新"的那一帧。
  Completer<int>? likeCompleter;
  @override
  bool get isOffline => false;

  @override
  Future<PostPage> fetchPosts({
    int page = 1,
    int pageSize = 8,
    String? category,
    String? tag,
    String keyword = '',
    CancelToken? cancelToken,
  }) async {
    if (failList) {
      throw const AppException(AppErrorKind.network, '假装断网');
    }
    return PostPage(
      items: items,
      total: items.length,
      page: page,
      pageSize: pageSize,
      hasMore: false,
      totalPages: 1,
      offline: false,
    );
  }

  @override
  Future<List<TagCount>> tags() async => const <TagCount>[
    TagCount(name: '性能优化', postCount: 2),
  ];

  @override
  Future<Post> fetchPost(int id, {CancelToken? cancelToken}) async {
    return samplePost(id);
  }

  @override
  Future<int> like(int id) async {
    final gate = likeCompleter;
    if (gate != null) {
      return gate.future;
    }
    if (failLike) {
      throw const AppException(AppErrorKind.network, '假装点赞失败');
    }
    return 11;
  }
}
