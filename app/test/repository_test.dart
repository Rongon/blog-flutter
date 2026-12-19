import 'dart:convert';

import 'package:blog_demo/data/app_exception.dart';
import 'package:blog_demo/data/post_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const String _fixture = '''
{
  "posts": [
    {"slug": "preload-ab-test", "title": "一条 preload 值多少毫秒", "summary": "预加载实测", "coverUrl": "",
     "readingMinutes": 6, "publishedAt": "2026-04-20",
     "category": {"name": "技术", "slug": "tech"}, "tags": ["性能优化"], "body": "preload 的收益"},
    {"slug": "one-deploy-two-sites", "title": "一次部署到底改了什么", "summary": "部署清单", "coverUrl": "",
     "readingMinutes": 8, "publishedAt": "2026-05-02",
     "category": {"name": "技术", "slug": "tech"}, "tags": ["部署"], "body": "release 的副作用"},
    {"slug": "coastline-notes", "title": "海岸线笔记", "summary": "旅行记录", "coverUrl": "",
     "readingMinutes": 3, "publishedAt": "2026-03-01",
     "category": {"name": "旅行", "slug": "travel"}, "tags": ["旅行"], "body": "海边的下午"}
  ]
}
''';

LocalPostRepository _local() =>
    LocalPostRepository(loadAsset: () async => _fixture);

void main() {
  group('LocalPostRepository', () {
    test('按 publishedAt 降序排列', () async {
      final page = await _local().fetchPosts(pageSize: 10);
      expect(
        page.items.map((p) => p.slug).toList(),
        <String>['one-deploy-two-sites', 'preload-ab-test', 'coastline-notes'],
      );
    });

    test('按 pageSize 切片并正确给出 hasMore', () async {
      final repo = _local();
      final first = await repo.fetchPosts(page: 1, pageSize: 2);
      expect(first.items.length, 2);
      expect(first.items.first.slug, 'one-deploy-two-sites');
      expect(first.hasMore, isTrue);
      expect(first.total, 3);
      expect(first.pageCount, 2);

      final second = await repo.fetchPosts(page: 2, pageSize: 2);
      expect(second.items.single.slug, 'coastline-notes');
      expect(second.hasMore, isFalse);
    });

    test('按分类过滤', () async {
      final page = await _local().fetchPosts(category: 'travel');
      expect(page.total, 1);
      expect(page.items.single.slug, 'coastline-notes');
    });

    test('按标签过滤', () async {
      final page = await _local().fetchPosts(tag: '性能优化');
      expect(page.items.single.slug, 'preload-ab-test');
    });

    test('关键字能搜到正文（大小写不敏感）', () async {
      final page = await _local().fetchPosts(keyword: 'RELEASE');
      expect(page.items.single.slug, 'one-deploy-two-sites');
    });

    test('越界页返回空列表而不是抛错', () async {
      final page = await _local().fetchPosts(page: 99, pageSize: 10);
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('fetchPost 按 slug 找；找不到抛 AppException(notFound)', () async {
      final repo = _local();
      final post = await repo.fetchPost('preload-ab-test');
      expect(post.title, '一条 preload 值多少毫秒');

      await expectLater(
        repo.fetchPost('no-such-post'),
        throwsA(
          isA<AppException>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.notFound,
          ),
        ),
      );
    });

    test('tags 统计每个标签的文章数', () async {
      final tags = await _local().tags();
      expect(tags.map((t) => t.name).toSet(), <String>{'性能优化', '部署', '旅行'});
      for (final tag in tags) {
        expect(tag.postCount, 1);
      }
    });
  });

  test('本地文章数据格式不对时抛 AppException 而不是 FormatException', () async {
    final repo = LocalPostRepository(loadAsset: () async => '[]');
    await expectLater(
      repo.fetchPosts(),
      throwsA(isA<AppException>()),
    );
  });

  test('文章缺 slug 时抛 AppException(decode)', () async {
    final repo = LocalPostRepository(
      loadAsset: () async => '{"posts":[{"title":"没有 slug"}]}',
    );
    await expectLater(
      repo.fetchPosts(),
      throwsA(
        isA<AppException>().having(
          (e) => e.kind,
          'kind',
          AppErrorKind.decode,
        ),
      ),
    );
  });

  test('JSON 字符串能正常被解析（防止 fixture 写错导致测试假通过）', () {
    expect(jsonDecode(_fixture), isA<Map<String, dynamic>>());
  });
}
