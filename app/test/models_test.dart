import 'package:blog_demo/models/post.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PostSummary.fromJson', () {
    test('解析完整 JSON', () {
      final summary = PostSummary.fromJson(<String, dynamic>{
        'id': 7,
        'title': '一条 preload 值多少毫秒',
        'summary': '把预加载关掉再测一遍。',
        'coverUrl': 'assets/covers/preload-ab-test.webp',
        'readingMinutes': 6,
        'publishedAt': '2026-04-20',
        'category': <String, dynamic>{'name': '性能优化', 'slug': 'performance'},
        'tags': <String>['性能优化', 'Lighthouse'],
      });

      expect(summary.id, 7);
      expect(summary.category.slug, 'performance');
      expect(summary.publishedAt, DateTime(2026, 4, 20));
      expect(summary.tags, <String>['性能优化', 'Lighthouse']);
    });

    test('缺少 id 时抛 FormatException，而不是返回半个对象', () {
      expect(
        () => PostSummary.fromJson(<String, dynamic>{'title': '没有 id'}),
        throwsFormatException,
      );
    });

    test('字段缺失时有兜底，不产生 null', () {
      final summary = PostSummary.fromJson(<String, dynamic>{'id': 1});
      expect(summary.title, '(无标题)');
      expect(summary.category.slug, 'unknown');
      expect(summary.readingMinutes, 1);
      expect(summary.publishedAt.year, 1970);
      expect(summary.tags, isEmpty);
    });
  });

  group('Post.paragraphs', () {
    test('空行被丢弃，首尾空白被裁掉', () {
      final post = Post.fromJson(<String, dynamic>{
        'id': 1,
        'body': '  第一段  \n\n\n第二段\n   \n第三段\n',
      });
      expect(post.paragraphs, <String>['第一段', '第二段', '第三段']);
    });

    test('正文为空时返回空列表', () {
      final post = Post.fromJson(<String, dynamic>{'id': 1});
      expect(post.paragraphs, isEmpty);
    });
  });

  group('PostPage.fromJson', () {
    test('按 total 与 page*pageSize 推断 hasMore', () {
      final page = PostPage.fromJson(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'id': 1},
          <String, dynamic>{'id': 2},
        ],
        'total': 9,
        'page': 1,
        'pageSize': 2,
      });
      expect(page.items.length, 2);
      expect(page.hasMore, isTrue);
    });

    test('items 不是数组时抛 FormatException', () {
      expect(
        () => PostPage.fromJson(<String, dynamic>{'items': 'oops'}),
        throwsFormatException,
      );
    });
  });
}
