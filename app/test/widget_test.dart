import 'package:blog_demo/main.dart';
import 'package:blog_demo/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('外壳有五个底部入口，默认停在首页', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          repositoryProvider.overrideWithValue(FakePostRepository()),
          sessionStoreProvider.overrideWithValue(FakeSessionStore()),
          blogApiProvider.overrideWithValue(FakeBlogApi()),
        ],
        child: const BlogApp(),
      ),
    );
    await tester.pumpAndSettle();

    for (final label in <String>['首页', '文章', '项目', '关于', '我的']) {
      expect(find.text(label), findsOneWidget);
    }
    // 首页的标题文案
    expect(find.textContaining('我做大前端'), findsOneWidget);
  });
}
