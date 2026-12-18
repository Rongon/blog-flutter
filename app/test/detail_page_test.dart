import 'package:blog_demo/data/post_repository.dart';
import 'package:blog_demo/state/providers.dart';
import 'package:blog_demo/ui/pages/detail_page.dart';
import 'package:blog_demo/ui/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

Widget _app(Widget home, PostRepository repo) {
  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [repositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(theme: buildAppTheme(Brightness.light), home: home),
  );
}

/// 详情页顶部有 3:2 的封面，默认 800x600 的测试视口会把正文挤出屏幕，
/// 让 find 落空。这里给测试一个更高的视口，而不是去改页面布局。
void _tallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('详情页渲染标题与正文段落', (tester) async {
    _tallViewport(tester);
    await tester.pumpWidget(
      _app(const DetailPage(postId: 1), FakePostRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text('示例文章标题'), findsOneWidget);
    expect(find.text('第一段正文。'), findsOneWidget);
    expect(find.text('第二段正文。'), findsOneWidget);
  });

  testWidgets('不显示点赞与浏览量（没有真实互动数据就不编）', (tester) async {
    _tallViewport(tester);
    await tester.pumpWidget(
      _app(const DetailPage(postId: 1), FakePostRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.favorite_border), findsNothing);
    expect(find.textContaining('次浏览'), findsNothing);
    expect(find.textContaining('赞'), findsNothing);
  });
}
