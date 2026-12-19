import 'dart:async';

import 'package:blog_demo/data/app_exception.dart';
import 'package:blog_demo/data/blog_api.dart';
import 'package:blog_demo/data/post_repository.dart';
import 'package:blog_demo/models/comment.dart';
import 'package:blog_demo/models/post.dart';
import 'package:blog_demo/state/providers.dart';
import 'package:dio/dio.dart';

PostSummary sampleSummary(
  String slug, {
  String title = '示例文章标题',
  String categorySlug = 'tech',
}) {
  return PostSummary(
    slug: slug,
    title: title,
    summary: '这是 $slug 这篇文章的摘要。',
    category: Category(name: '技术', slug: categorySlug),
    coverUrl: '',
    readingMinutes: 5,
    publishedAt: DateTime.utc(2026, 10, 19),
    tags: const <String>['性能优化'],
  );
}

Post samplePost(String slug, {String title = '示例文章标题'}) {
  final base = sampleSummary(slug, title: title);
  return Post(
    slug: base.slug,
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
  FakePostRepository({List<PostSummary>? items, this.failList = false})
    : items = items ?? <PostSummary>[sampleSummary('first-screen'), sampleSummary('preload')];

  final List<PostSummary> items;
  bool failList;

  @override
  Future<PostPage> fetchPosts({
    int page = 1,
    int pageSize = 8,
    String? category,
    String? tag,
    String keyword = '',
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
    );
  }

  @override
  Future<List<TagCount>> tags() async => const <TagCount>[
    TagCount(name: '性能优化', postCount: 2),
  ];

  @override
  Future<Post> fetchPost(String slug) async {
    return samplePost(slug);
  }
}

/// 内存里的会话存储，替代 flutter_secure_storage（widget test 里没有插件通道）。
class FakeSessionStore implements SessionStore {
  AuthSession? saved;
  int saveCalls = 0;
  int clearCalls = 0;

  @override
  Future<AuthSession?> read() async => saved;

  @override
  Future<void> save(AuthSession session) async {
    saveCalls++;
    saved = session;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    saved = null;
  }
}

/// 假后端：GitHub 登录换 code 与评论增删查，不碰网络。
class FakeBlogApi extends BlogApi {
  FakeBlogApi({AuthUser? user})
    : user =
          user ??
          const AuthUser(
            id: 'u-1',
            login: 'Rongon',
            name: '曾泽龙',
            avatarUrl: '',
          ),
      super(dio: Dio());

  final AuthUser user;

  int exchangeCalls = 0;
  int addCalls = 0;
  int deleteCalls = 0;
  int commentsCalls = 0;
  final List<Comment> stored = <Comment>[];
  Object? exchangeError;
  Object? commentsError;
  Object? addError;
  Object? deleteError;
  Object? meError;

  /// 不为空时 addComment 会挂起等它完成，用来观察「乐观更新」的那一帧。
  Completer<Comment>? addGate;

  @override
  Future<AuthSession> exchangeCode(String code) async {
    exchangeCalls++;
    final error = exchangeError;
    if (error != null) {
      throw error;
    }
    return AuthSession(token: 'fake-token-$code', user: user);
  }

  @override
  Future<AuthUser> me(String token) async {
    final error = meError;
    if (error != null) {
      throw error;
    }
    return user;
  }

  @override
  Future<List<Comment>> comments(String postSlug) async {
    commentsCalls++;
    final error = commentsError;
    if (error != null) {
      throw error;
    }
    return stored
        .where((c) => c.postSlug == postSlug)
        .toList(growable: false);
  }

  @override
  Future<Comment> addComment({
    required String postSlug,
    required String body,
    required String clientId,
    required String token,
  }) async {
    addCalls++;
    final gate = addGate;
    if (gate != null) {
      return gate.future;
    }
    final error = addError;
    if (error != null) {
      throw error;
    }
    final saved = Comment(
      id: 'c-$addCalls',
      postSlug: postSlug,
      authorId: user.id,
      authorName: user.displayName,
      body: body,
      createdAt: '2026-12-19T04:00:00.000Z',
      clientId: clientId,
    );
    stored.insert(0, saved);
    return saved;
  }

  @override
  Future<void> deleteComment({
    required String id,
    required String token,
  }) async {
    deleteCalls++;
    final error = deleteError;
    if (error != null) {
      throw error;
    }
    stored.removeWhere((c) => c.id == id);
  }
}
