import 'package:blog_demo/data/app_exception.dart';
import 'package:blog_demo/models/comment.dart';
import 'package:blog_demo/state/providers.dart';
import 'package:blog_demo/ui/pages/mine_page.dart';
import 'package:blog_demo/ui/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> flush() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  group('AuthController：GitHub 登录（code 换会话）', () {
    test('completeLogin 成功后保存会话并进入登录态', () async {
      final api = FakeBlogApi();
      final store = FakeSessionStore();
      final container = ProviderContainer(
        overrides: [
          blogApiProvider.overrideWithValue(api),
          sessionStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authProvider.future);
      expect(container.read(authProvider).value!.isLoggedIn, isFalse);

      await container.read(authProvider.notifier).completeLogin('abc123');

      final state = container.read(authProvider).value!;
      expect(api.exchangeCalls, 1);
      expect(state.isLoggedIn, isTrue);
      expect(state.user!.displayName, '曾泽龙');
      expect(store.saved!.token, 'fake-token-abc123');
    });

    test('completeLogin 失败时保留原状态并记录错误文案', () async {
      final api = FakeBlogApi()
        ..exchangeError = const AppException(
          AppErrorKind.decode,
          '登录码已失效，请重新登录。',
        );
      final store = FakeSessionStore();
      final container = ProviderContainer(
        overrides: [
          blogApiProvider.overrideWithValue(api),
          sessionStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authProvider.future);
      await container.read(authProvider.notifier).completeLogin('expired');

      final state = container.read(authProvider).value!;
      expect(state.isLoggedIn, isFalse);
      expect(state.error, '登录码已失效，请重新登录。');
      expect(store.saved, isNull);
    });

    test('启动时读取本地会话；/auth/me 返回 401 才清掉登录态', () async {
      final api = FakeBlogApi()
        ..meError = const AppException(
          AppErrorKind.unauthorized,
          '登录状态已失效，请重新登录。',
        );
      final store = FakeSessionStore()
        ..saved = const AuthSession(
          token: 'old-token',
          user: AuthUser(id: 'u-1', login: 'Rongon', name: '曾泽龙'),
        );
      final container = ProviderContainer(
        overrides: [
          blogApiProvider.overrideWithValue(api),
          sessionStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authProvider.future);
      // 先信任本地会话
      expect(container.read(authProvider).value!.isLoggedIn, isTrue);

      // 等 _verify 完成（401 → 清会话）
      await flush();
      expect(container.read(authProvider).value!.isLoggedIn, isFalse);
      expect(store.saved, isNull);
      expect(store.clearCalls, 1);
    });

    test('网络失败时不踢人', () async {
      final api = FakeBlogApi()
        ..meError = const AppException(AppErrorKind.network, '断网');
      final store = FakeSessionStore()
        ..saved = const AuthSession(
          token: 'old-token',
          user: AuthUser(id: 'u-1', login: 'Rongon', name: '曾泽龙'),
        );
      final container = ProviderContainer(
        overrides: [
          blogApiProvider.overrideWithValue(api),
          sessionStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authProvider.future);
      await flush();
      expect(container.read(authProvider).value!.isLoggedIn, isTrue);
    });
  });

  testWidgets('「我的」页：已登录显示 GitHub 名称与退出，退出后变未登录', (tester) async {
    final store = FakeSessionStore()
      ..saved = const AuthSession(
        token: 'fake-token',
        user: AuthUser(id: 'u-1', login: 'Rongon', name: '曾泽龙'),
      );
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          sessionStoreProvider.overrideWithValue(store),
          blogApiProvider.overrideWithValue(FakeBlogApi()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const Scaffold(body: MinePage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('曾泽龙'), findsWidgets);
    expect(find.text('已登录 · 可以评论'), findsOneWidget);
    expect(find.text('未登录'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, '退出'));
    await tester.pumpAndSettle();

    expect(find.text('未登录'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '用 GitHub 登录'), findsOneWidget);
    expect(store.saved, isNull);
  });

  testWidgets('「我的」页：未登录显示 GitHub 登录按钮，不再有昵称密码与改地址入口', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          sessionStoreProvider.overrideWithValue(FakeSessionStore()),
          blogApiProvider.overrideWithValue(FakeBlogApi()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const Scaffold(body: MinePage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('未登录'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '用 GitHub 登录'), findsOneWidget);
    // 旧入口全部撤掉
    expect(find.text('服务端地址'), findsOneWidget); // 只读展示，不再可点改
    expect(find.textContaining('Flask'), findsNothing);
    expect(find.textContaining('SQL Server'), findsNothing);
    expect(find.textContaining('留言'), findsNothing);
  });
}
