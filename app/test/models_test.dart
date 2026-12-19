import 'package:blog_demo/models/comment.dart';
import 'package:blog_demo/models/post.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PostSummary.fromJson', () {
    test('解析完整 JSON', () {
      final summary = PostSummary.fromJson(<String, dynamic>{
        'slug': 'preload-ab-test',
        'title': '一条 preload 值多少毫秒',
        'summary': '把预加载关掉再测一遍。',
        'coverUrl': 'assets/covers/preload-ab-test.webp',
        'readingMinutes': 6,
        'publishedAt': '2026-04-20',
        'category': <String, dynamic>{'name': '技术', 'slug': 'tech'},
        'tags': <String>['性能优化', 'Lighthouse'],
      });

      expect(summary.slug, 'preload-ab-test');
      expect(summary.category.slug, 'tech');
      expect(summary.publishedAt, DateTime(2026, 4, 20));
      expect(summary.tags, <String>['性能优化', 'Lighthouse']);
    });

    test('缺少 slug 时抛 FormatException，而不是返回半个对象', () {
      expect(
        () => PostSummary.fromJson(<String, dynamic>{'title': '没有 slug'}),
        throwsFormatException,
      );
    });

    test('字段缺失时有兜底，不产生 null', () {
      final summary = PostSummary.fromJson(<String, dynamic>{'slug': 'a'});
      expect(summary.title, '(无标题)');
      expect(summary.category.slug, 'unknown');
      expect(summary.readingMinutes, 1);
      expect(summary.publishedAt.year, 1970);
      expect(summary.tags, isEmpty);
    });

    test('正文里的旧 id 字段被忽略（评论主键已换成 slug）', () {
      final post = Post.fromJson(<String, dynamic>{
        'slug': 'a',
        'id': 99,
        'body': 'hello',
      });
      expect(post.slug, 'a');
      expect(post.body, 'hello');
    });
  });

  group('Post.paragraphs', () {
    test('空行被丢弃，首尾空白被裁掉', () {
      final post = Post.fromJson(<String, dynamic>{
        'slug': 'a',
        'body': '  第一段  \n\n\n第二段\n   \n第三段\n',
      });
      expect(post.paragraphs, <String>['第一段', '第二段', '第三段']);
    });

    test('正文为空时返回空列表', () {
      final post = Post.fromJson(<String, dynamic>{'slug': 'a'});
      expect(post.paragraphs, isEmpty);
    });
  });

  group('PostPage.fromJson', () {
    test('按 total 与 page*pageSize 推断 hasMore', () {
      final page = PostPage.fromJson(<String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{'slug': 'a'},
          <String, dynamic>{'slug': 'b'},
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

  group('AuthUser.fromJson', () {
    test('解析 github 登录返回的用户', () {
      final user = AuthUser.fromJson(<String, dynamic>{
        'id': '0b2e7a1c-1111-2222-3333-abcdefabcdef',
        'login': 'rongon',
        'name': '曾泽龙',
        'avatarUrl': 'https://avatars.githubusercontent.com/u/1',
      });
      expect(user.login, 'rongon');
      expect(user.name, '曾泽龙');
      expect(user.displayName, '曾泽龙');
    });

    test('name 缺失时回落到 login；login 是空白时回落到匿名', () {
      expect(
        AuthUser.fromJson(<String, dynamic>{
          'id': 'x',
          'login': 'rongon',
        }).displayName,
        'rongon',
      );
      expect(
        AuthUser.fromJson(<String, dynamic>{'id': 'x', 'login': ' '}).displayName,
        '匿名',
      );
    });

    test('缺少 id 或 login 时抛 FormatException', () {
      expect(
        () => AuthUser.fromJson(<String, dynamic>{'login': 'rongon'}),
        throwsFormatException,
      );
      expect(
        () => AuthUser.fromJson(<String, dynamic>{'id': 'x'}),
        throwsFormatException,
      );
    });

    test('空字符串的 name 回落到 login', () {
      final user = AuthUser.fromJson(<String, dynamic>{
        'id': 'x',
        'login': 'rongon',
        'name': '',
        'avatarUrl': '',
      });
      expect(user.displayName, 'rongon');
    });
  });

  group('AuthSession.fromJson', () {
    test('解析 token 与 user', () {
      final session = AuthSession.fromJson(<String, dynamic>{
        'token': 'abc.def.ghi',
        'user': <String, dynamic>{'id': 'u1', 'login': 'rongon'},
      });
      expect(session.token, 'abc.def.ghi');
      expect(session.user.login, 'rongon');
    });

    test('缺少 token 或 user 时抛 FormatException', () {
      expect(
        () => AuthSession.fromJson(<String, dynamic>{'user': <String, dynamic>{'id': 'u1', 'login': 'r'}}),
        throwsFormatException,
      );
      expect(
        () => AuthSession.fromJson(<String, dynamic>{'token': 't'}),
        throwsFormatException,
      );
    });
  });

  group('Comment.fromJson', () {
    final base = <String, dynamic>{
      'id': 'c-1',
      'postSlug': 'preload-ab-test',
      'authorId': 'u-1',
      'authorName': '曾泽龙',
      'body': '写得好',
      'createdAt': '2026-12-19T04:00:00.000Z',
      'clientId': 'cl-1',
    };

    test('解析完整 JSON', () {
      final c = Comment.fromJson(base);
      expect(c.id, 'c-1');
      expect(c.postSlug, 'preload-ab-test');
      expect(c.authorId, 'u-1');
      expect(c.authorName, '曾泽龙');
      expect(c.body, '写得好');
      expect(c.clientId, 'cl-1');
      expect(c.pending, isFalse);
    });

    test('authorName 缺失时显示匿名', () {
      final c = Comment.fromJson(<String, dynamic>{
        ...base,
        'authorName': null,
      });
      expect(c.authorName, '匿名');
    });

    test('id 缺失时抛 FormatException', () {
      expect(
        () => Comment.fromJson(<String, dynamic>{...base, 'id': null}),
        throwsFormatException,
      );
    });

    test('copyWith 可标记 pending', () {
      final c = Comment.fromJson(base);
      final local = c.copyWith(pending: true);
      expect(local.id, c.id);
      expect(local.pending, isTrue);
      expect(local.body, c.body);
    });
  });
}
