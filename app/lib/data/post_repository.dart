import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/post.dart';
import 'app_exception.dart';

/// 文章数据层对外只暴露这一个接口，UI 与状态层都依赖它而不是资源路径。
///
/// 文章不走网络：Flutter 端读的是构建期从 web 仓库 content/posts 生成的
/// `assets/posts.json`，离线也能完整展示（登录与评论才需要网络）。
abstract interface class PostRepository {
  Future<PostPage> fetchPosts({
    int page = 1,
    int pageSize = 8,
    String? category,
    String? tag,
    String keyword = '',
  });

  /// 标签 + 文章数，给文章页的标签筛选用。
  Future<List<TagCount>> tags();

  Future<Post> fetchPost(String slug);
}

/// 读打包进 App 的 `assets/posts.json`。
class LocalPostRepository implements PostRepository {
  LocalPostRepository({Future<String> Function()? loadAsset})
    : _loadAsset =
          loadAsset ?? (() => rootBundle.loadString('assets/posts.json'));

  final Future<String> Function() _loadAsset;

  List<Post>? _cache;

  Future<List<Post>> _all() async {
    final cached = _cache;
    if (cached != null) {
      return cached;
    }
    final raw = await _loadAsset();
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const AppException(AppErrorKind.decode, '本地文章数据不是合法的 JSON');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const AppException(AppErrorKind.decode, '本地文章数据格式不正确');
    }
    final posts = decoded['posts'];
    if (posts is! List) {
      throw const AppException(AppErrorKind.decode, '本地文章数据缺少 posts');
    }
    final List<Post> parsed;
    try {
      parsed = posts
          .whereType<Map<String, dynamic>>()
          .map(Post.fromJson)
          .toList(growable: false)
        ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    } on FormatException catch (e) {
      throw AppException(AppErrorKind.decode, '本地文章数据格式不正确：${e.message}');
    }
    _cache = parsed;
    return parsed;
  }

  @override
  Future<PostPage> fetchPosts({
    int page = 1,
    int pageSize = 8,
    String? category,
    String? tag,
    String keyword = '',
  }) async {
    final all = await _all();
    final kw = keyword.trim().toLowerCase();
    final filtered = all
        .where((post) {
          final matchCategory =
              category == null || post.category.slug == category;
          if (!matchCategory) {
            return false;
          }
          if (tag != null && tag.isNotEmpty && !post.tags.contains(tag)) {
            return false;
          }
          if (kw.isEmpty) {
            return true;
          }
          return post.title.toLowerCase().contains(kw) ||
              post.summary.toLowerCase().contains(kw) ||
              post.body.toLowerCase().contains(kw) ||
              post.tags.any((t) => t.toLowerCase().contains(kw));
        })
        .toList(growable: false);

    final start = (page - 1) * pageSize;
    final items = start >= filtered.length
        ? const <PostSummary>[]
        : filtered.sublist(start, (start + pageSize).clamp(0, filtered.length));

    return PostPage(
      items: items,
      total: filtered.length,
      page: page,
      pageSize: pageSize,
      hasMore: start + items.length < filtered.length,
      totalPages: filtered.isEmpty
          ? 1
          : (filtered.length + pageSize - 1) ~/ pageSize,
    );
  }

  @override
  Future<Post> fetchPost(String slug) async {
    final all = await _all();
    for (final post in all) {
      if (post.slug == slug) {
        return post;
      }
    }
    throw AppException(AppErrorKind.notFound, '本地数据里没有 slug=$slug 的文章');
  }

  /// 标签现算，保证断网也能按标签筛。
  @override
  Future<List<TagCount>> tags() async {
    final all = await _all();
    final counts = <String, int>{};
    for (final post in all) {
      for (final tag in post.tags) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    final list = counts.entries
        .map((e) => TagCount(name: e.key, postCount: e.value))
        .toList()
      ..sort((a, b) => b.postCount.compareTo(a.postCount));
    return list;
  }
}
