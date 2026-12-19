import 'package:blog_demo/data/post_repository.dart';
import 'package:blog_demo/models/comment.dart';
import 'package:blog_demo/state/providers.dart';
import 'package:blog_demo/ui/pages/detail_page.dart';
import 'package:blog_demo/ui/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

Widget _app(
  Widget home, {
  PostRepository? repo,
  FakeSessionStore? store,
  FakeBlogApi? api,
}) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      repositoryProvider.overrideWithValue(repo ?? FakePostRepository()),
      sessionStoreProvider.overrideWithValue(store ?? FakeSessionStore()),
      blogApiProvider.overrideWithValue(api ?? FakeBlogApi()),
    ],
    child: MaterialApp(theme: buildAppTheme(Brightness.light), home: home),
  );
}

/// 详情页顶部有 3:2 的封面，默认 800x600 的测试视口会把正文挤出屏幕，
/// 让 find 落空。这里给测试一个更高的视口，而不是去改页面布局。
void _tallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

FakeSessionStore _loggedInStore() {
  final store = FakeSessionStore();
  store.saved = const AuthSession(
    token: 'fake-token',
    user: AuthUser(id: 'u-1', login: 'Rongon', name: '曾泽龙'),
  );
  return store;
}

void main() {
  testWidgets('详情页渲染标题与正文段落', (tester) async {
    _tallViewport(tester);
    await tester.pumpWidget(
      _app(const DetailPage(slug: 'first-screen')),
    );
    await tester.pumpAndSettle();

    expect(find.text('示例文章标题'), findsOneWidget);
    expect(find.text('第一段正文。'), findsOneWidget);
    expect(find.text('第二段正文。'), findsOneWidget);
  });

  testWidgets('不显示点赞与浏览量（没有真实互动数据就不编）', (tester) async {
    _tallViewport(tester);
    await tester.pumpWidget(
      _app(const DetailPage(slug: 'first-screen')),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.favorite_border), findsNothing);
    expect(find.textContaining('次浏览'), findsNothing);
    expect(find.textContaining('赞'), findsNothing);
  });

  testWidgets('未登录：评论区提示登录，给出 GitHub 登录按钮，空态文案对齐 web', (tester) async {
    _tallViewport(tester);
    await tester.pumpWidget(
      _app(const DetailPage(slug: 'first-screen')),
    );
    await tester.pumpAndSettle();

    expect(find.text('评论'), findsOneWidget);
    expect(find.text('评论需要先登录。'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '用 GitHub 登录'), findsOneWidget);
    expect(find.text('还没有评论。第一条留给谁？'), findsOneWidget);
    // 旧的昵称/密码 / 留言文案不应再出现
    expect(find.textContaining('留言'), findsNothing);
    expect(find.textContaining('说点什么…'), findsNothing);
  });

  testWidgets('已登录：显示评论输入框，发表后评论上屏并清空草稿', (tester) async {
    _tallViewport(tester);
    final api = FakeBlogApi();
    await tester.pumpWidget(
      _app(const DetailPage(slug: 'first-screen'), store: _loggedInStore(), api: api),
    );
    await tester.pumpAndSettle();

    // Text.rich 拆成了三个 span，文本仍可整体匹配
    expect(find.text('以 曾泽龙 的身份发言', findRichText: true), findsOneWidget);
    expect(find.text('还没有评论。第一条留给谁？'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '写得好');
    await tester.tap(find.widgetWithText(FilledButton, '发表'));
    await tester.pumpAndSettle();

    expect(api.addCalls, 1);
    expect(find.text('写得好'), findsOneWidget);
    expect(find.text('曾泽龙'), findsWidgets);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, isEmpty);
  });

  testWidgets('已登录：删除自己的评论需要二次确认', (tester) async {
    _tallViewport(tester);
    final api = FakeBlogApi();
    api.stored.add(
      const Comment(
        id: 'c-1',
        postSlug: 'first-screen',
        authorId: 'u-1',
        authorName: '曾泽龙',
        body: '旧评论',
        createdAt: '2026-12-19T04:00:00.000Z',
        clientId: 'cl-1',
      ),
    );
    await tester.pumpWidget(
      _app(const DetailPage(slug: 'first-screen'), store: _loggedInStore(), api: api),
    );
    await tester.pumpAndSettle();

    expect(find.text('旧评论'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(TextButton, '删除'));
    await tester.tap(find.widgetWithText(TextButton, '删除'));
    await tester.pumpAndSettle();

    expect(find.text('删掉这条评论？删了就找不回来了。'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '删掉'));
    await tester.pumpAndSettle();

    expect(api.deleteCalls, 1);
    expect(find.text('旧评论'), findsNothing);
    expect(find.text('还没有评论。第一条留给谁？'), findsOneWidget);
  });

  testWidgets('别人的评论不显示删除按钮', (tester) async {
    _tallViewport(tester);
    final api = FakeBlogApi();
    api.stored.add(
      const Comment(
        id: 'c-2',
        postSlug: 'first-screen',
        authorId: 'someone-else',
        authorName: '路人',
        body: '别人的评论',
        createdAt: '2026-12-19T04:00:00.000Z',
        clientId: 'cl-2',
      ),
    );
    await tester.pumpWidget(
      _app(const DetailPage(slug: 'first-screen'), store: _loggedInStore(), api: api),
    );
    await tester.pumpAndSettle();

    expect(find.text('别人的评论'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '删除'), findsNothing);
  });
}
