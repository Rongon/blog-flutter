import 'package:blog_demo/data/post_repository.dart';
import 'package:blog_demo/models/post.dart';
import 'package:blog_demo/state/providers.dart';
import 'package:blog_demo/ui/pages/articles_page.dart';
import 'package:blog_demo/ui/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

Widget _app(Widget home, PostRepository repo) {
  return ProviderScope(
    // Riverpod 3 默认会给失败的 build 自动重试，测试里关掉才看得到错误态。
    retry: (retryCount, error) => null,
    overrides: [repositoryProvider.overrideWithValue(repo)],
    // 页面本身不含 Scaffold：它跑在 AppShell 的 Scaffold 里。
    child: MaterialApp(
      theme: buildAppTheme(Brightness.light),
      home: Scaffold(body: home),
    ),
  );
}

void main() {
  testWidgets('文章页能渲染出文章标题与分类', (tester) async {
    final repo = FakePostRepository(
      items: <PostSummary>[
        sampleSummary('preload', title: '一条 preload 值多少毫秒'),
        sampleSummary('one-deploy', title: '一次部署到底改了什么'),
      ],
    );

    await tester.pumpWidget(_app(const ArticlesPage(), repo));
    await tester.pumpAndSettle();

    expect(find.text('一条 preload 值多少毫秒'), findsOneWidget);
    expect(find.text('一次部署到底改了什么'), findsOneWidget);
    expect(find.text('技术博客'), findsOneWidget);
    expect(find.text('FLUTTER · VUE 3 · EXPRESS · POSTGRESQL'), findsOneWidget);
    // 分类与 web 端一致：技术 → 旅行（不再有已删掉的「行业观察」）
    for (final name in <String>['全部', '技术', '旅行']) {
      expect(find.widgetWithText(ChoiceChip, name), findsOneWidget);
    }
    expect(find.text('行业观察'), findsNothing);
  });

  testWidgets('不显示点赞与浏览（没有真实互动数据）', (tester) async {
    final repo = FakePostRepository();

    await tester.pumpWidget(_app(const ArticlesPage(), repo));
    await tester.pumpAndSettle();

    expect(find.textContaining('赞'), findsNothing);
    expect(find.textContaining('次浏览'), findsNothing);
  });

  testWidgets('没有文章时给出的不是空白页', (tester) async {
    final repo = FakePostRepository(items: const <PostSummary>[]);

    await tester.pumpWidget(_app(const ArticlesPage(), repo));
    await tester.pumpAndSettle();

    expect(find.textContaining('没有匹配的文章'), findsOneWidget);
  });

  testWidgets('文章读取失败时展示可重试的错误视图', (tester) async {
    final repo = FakePostRepository(failList: true);

    await tester.pumpWidget(_app(const ArticlesPage(), repo));
    await tester.pumpAndSettle();

    expect(find.textContaining('网络不可用'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
  });
}
