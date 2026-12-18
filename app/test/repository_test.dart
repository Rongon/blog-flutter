import 'dart:convert';
import 'dart:typed_data';

import 'package:blog_demo/data/app_exception.dart';
import 'package:blog_demo/data/post_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const String _fixture = '''
{
  "posts": [
    {"id": 1, "title": "一条 preload 值多少毫秒", "summary": "预加载实测", "coverUrl": "",
     "readingMinutes": 6, "publishedAt": "2026-04-20", "likeCount": 22, "viewCount": 280,
     "category": {"name": "性能优化", "slug": "performance"}, "body": "preload 的收益"},
    {"id": 2, "title": "一次部署到底改了什么", "summary": "部署清单", "coverUrl": "",
     "readingMinutes": 8, "publishedAt": "2026-05-02", "likeCount": 12, "viewCount": 150,
     "category": {"name": "工程化", "slug": "engineering"}, "body": "release 的副作用"}
  ]
}
''';

LocalPostRepository _local() =>
    LocalPostRepository(loadAsset: () async => _fixture);

void main() {
  group('LocalPostRepository', () {
    test('按 pageSize 切片并正确给出 hasMore', () async {
      final repo = _local();
      final first = await repo.fetchPosts(page: 1, pageSize: 1);
      expect(first.items.length, 1);
      expect(first.items.first.id, 1);
      expect(first.hasMore, isTrue);
      expect(first.offline, isTrue);

      final second = await repo.fetchPosts(page: 2, pageSize: 1);
      expect(second.items.first.id, 2);
      expect(second.hasMore, isFalse);
    });

    test('按分类过滤', () async {
      final page = await _local().fetchPosts(category: 'engineering');
      expect(page.total, 1);
      expect(page.items.single.id, 2);
    });

    test('关键字能搜到正文', () async {
      final page = await _local().fetchPosts(keyword: 'RELEASE');
      expect(page.items.single.id, 2);
    });

    test('越界页返回空列表而不是抛错', () async {
      final page = await _local().fetchPosts(page: 99, pageSize: 10);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });
  });

  group('PostRepositoryImpl 回落策略', () {
    test('后端不可达时回落本地数据，并标记 offline', () async {
      final dio = Dio()..httpClientAdapter = _FailingAdapter();
      final repo = PostRepositoryImpl(dio: dio, local: _local());

      final page = await repo.fetchPosts();
      expect(page.items.length, 2);
      expect(page.offline, isTrue);
      expect(repo.isOffline, isTrue);
    });

    test('404 不回落：文章真的不存在时，用兜底数据掩盖是错的', () async {
      final dio = Dio()..httpClientAdapter = _StatusAdapter(404);
      final repo = PostRepositoryImpl(dio: dio, local: _local());

      await expectLater(
        repo.fetchPost(999),
        throwsA(
          isA<AppException>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.notFound,
          ),
        ),
      );
        });

    test('JSON 解析失败也不把异常漏给 UI', () async {
      final dio = Dio()..httpClientAdapter = _BodyAdapter('not json at all');
      final repo = PostRepositoryImpl(dio: dio, local: _local());

      final page = await repo.fetchPosts();
      expect(page.offline, isTrue);
      expect(page.items.length, 2);
    });
  });

  test('本地兜底数据格式不对时抛 AppException 而不是 FormatException', () async {
    final repo = LocalPostRepository(loadAsset: () async => '[]');
    await expectLater(
      repo.fetchPosts(),
      throwsA(isA<AppException>()),
    );
  });

  test('JSON 字符串能正常被解析（防止 fixture 写错导致测试假通过）', () {
    expect(jsonDecode(_fixture), isA<Map<String, dynamic>>());
  });
}

class _FailingAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
      message: '模拟后端未启动',
    );
  }
}

class _StatusAdapter implements HttpClientAdapter {
  _StatusAdapter(this.status);

  final int status;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{'error': 'not found'}),
      status,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }
}

class _BodyAdapter implements HttpClientAdapter {
  _BodyAdapter(this.body);

  final String body;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      body,
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }
}
