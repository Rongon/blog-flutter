import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

import '../models/post.dart';
import 'app_exception.dart';

/// 数据层对外只暴露这一个接口，UI 与状态层都依赖它而不是 Dio / rootBundle。
abstract interface class PostRepository {
  Future<PostPage> fetchPosts({
    int page = 1,
    int pageSize = 8,
    String? category,
    String? tag,
    String keyword = '',
    CancelToken? cancelToken,
  });

  /// 标签 + 文章数，给文章页的标签筛选用。
  Future<List<TagCount>> tags();

  Future<Post> fetchPost(int id, {CancelToken? cancelToken});

  /// 返回点赞后的最新计数。
  Future<int> like(int id);

  /// 当前是否处于「后端不可达、走本地兜底数据」状态。
  bool get isOffline;
}

/// 本地兜底仓库：读打包进 App 的 `assets/posts.json`。
///
/// 这是「现场演示必须离线能跑」的落点——后端没开、网络断了，
/// 演示仍然完整，只是顶部会出现一条「离线数据」提示。
class LocalPostRepository {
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
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const AppException(AppErrorKind.decode, '本地兜底数据格式不正确');
    }
    final posts = decoded['posts'];
    if (posts is! List) {
      throw const AppException(AppErrorKind.decode, '本地兜底数据缺少 posts');
    }
    final parsed = posts
        .whereType<Map<String, dynamic>>()
        .map(Post.fromJson)
        .toList(growable: false);
    _cache = parsed;
    return parsed;
  }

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
      totalPages: filtered.isEmpty ? 1 : (filtered.length + pageSize - 1) ~/ pageSize,
      offline: true,
    );
  }

  Future<Post> fetchPost(int id) async {
    final all = await _all();
    for (final post in all) {
      if (post.id == id) {
        return post;
      }
    }
    throw AppException(AppErrorKind.notFound, '本地数据里没有 id=$id 的文章');
  }

  Future<int> like(int id) async => 0;

  /// 本地兜底时标签现算，保证断网也能按标签筛。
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

/// 真实仓库：先打后端，失败则回落到 [LocalPostRepository]。
///
/// 回落规则是这一层的核心契约：
/// - 已取消的请求 → 原样抛出，绝不回落（否则快速切分类会闪出离线数据）；
/// - 404 → 原样抛出（文章真的没了，用兜底数据掩盖是错的）；
/// - 其余错误 → 切离线并用本地数据顶上，同时记住 `isOffline`。
class PostRepositoryImpl implements PostRepository {
  PostRepositoryImpl({
    required this.dio,
    required this.local,
    this.apiPath = '/api/posts',
  });

  final Dio dio;
  final LocalPostRepository local;
  final String apiPath;

  bool _offline = false;

  @override
  bool get isOffline => _offline;

  bool _canFallback(AppException error, CancelToken? cancelToken) {
    if (cancelToken?.isCancelled ?? false) {
      return false;
    }
    return error.kind != AppErrorKind.cancelled &&
        error.kind != AppErrorKind.notFound;
  }

  @override
  Future<PostPage> fetchPosts({
    int page = 1,
    int pageSize = 8,
    String? category,
    String? tag,
    String keyword = '',
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await dio.get<dynamic>(
        apiPath,
        queryParameters: <String, dynamic>{
          'page': page,
          'pageSize': pageSize,
          if (category != null && category.isNotEmpty) 'category': category,
          if (tag != null && tag.isNotEmpty) 'tag': tag,
          if (keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
        },
        cancelToken: cancelToken,
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const AppException(AppErrorKind.decode, '响应不是 JSON 对象');
      }
      _offline = false;
      return PostPage.fromJson(data);
    } on DioException catch (e) {
      final error = AppException.fromDio(e);
      if (!_canFallback(error, cancelToken)) {
        throw error;
      }
      _offline = true;
      return local.fetchPosts(
        page: page,
        pageSize: pageSize,
        category: category,
        tag: tag,
        keyword: keyword,
      );
    } on FormatException {
      _offline = true;
      return local.fetchPosts(
        page: page,
        pageSize: pageSize,
        category: category,
        tag: tag,
        keyword: keyword,
      );
    }
  }

  @override
  Future<Post> fetchPost(int id, {CancelToken? cancelToken}) async {
    try {
      final response = await dio.get<dynamic>(
        '$apiPath/$id',
        cancelToken: cancelToken,
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const AppException(AppErrorKind.decode, '响应不是 JSON 对象');
      }
      _offline = false;
      return Post.fromJson(data);
    } on DioException catch (e) {
      final error = AppException.fromDio(e);
      if (!_canFallback(error, cancelToken)) {
        throw error;
      }
      _offline = true;
      return local.fetchPost(id);
    } on FormatException {
      _offline = true;
      return local.fetchPost(id);
    }
  }

  @override
  Future<List<TagCount>> tags() async => local.tags();

  @override
  Future<int> like(int id) async {
    try {
      final response = await dio.post<dynamic>('$apiPath/$id/like');
      final data = response.data;
      if (data is Map<String, dynamic> && data['likeCount'] is int) {
        _offline = false;
        return data['likeCount'] as int;
      }
      throw const AppException(AppErrorKind.decode, '点赞响应缺少 likeCount');
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }
}
