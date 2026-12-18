import 'package:blog_demo/data/social_api.dart';
import 'package:blog_demo/models/comment.dart';
import 'package:blog_demo/models/post.dart';
import 'package:blog_demo/state/providers.dart';
import 'package:blog_demo/ui/pages/mine_page.dart';
import 'package:blog_demo/ui/theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 假接口：登录只看昵称密码是不是这两个值，不碰网络。
class FakeSocialApi extends SocialApi {
  FakeSocialApi() : super(dio: Dio());

  int loginCalls = 0;

  @override
  Future<AuthSession> login({
    required String nickname,
    required String password,
  }) async {
    loginCalls++;
    if (nickname == 'Rongon' && password == 'demo123456') {
      return AuthSession(
        token: 'fake-token',
        user: AuthUser(id: 1, nickname: nickname),
      );
    }
    throw StateError('bad credentials');
  }

  @override
  Future<void> logout(String token) async {}

  @override
  Future<List<TagCount>> tags() async => const <TagCount>[];

  @override
  Future<List<Comment>> comments(int postId) async => const <Comment>[];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('登录成功后「我的」页显示昵称，并可退出', (tester) async {
    final api = FakeSocialApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [socialApiProvider.overrideWithValue(api)],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const Scaffold(body: MinePage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('未登录'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '昵称'), 'Rongon');
    await tester.enterText(
      find.widgetWithText(TextField, '密码（至少 6 位）'),
      'demo123456',
    );
    await tester.tap(find.widgetWithText(FilledButton, '登录').last);
    await tester.pumpAndSettle();

    expect(api.loginCalls, 1);
    expect(find.text('Rongon'), findsWidgets);
    expect(find.text('未登录'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, '退出'));
    await tester.pumpAndSettle();
    expect(find.text('未登录'), findsOneWidget);
  });
}
