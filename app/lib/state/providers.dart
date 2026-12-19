import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_exception.dart';
import '../data/blog_api.dart';
import '../data/post_repository.dart';
import '../models/comment.dart';
import '../models/post.dart';

/// 后端地址：与 web 同一个域名（EdgeOne Function 的 `/api`）。
///
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8787`
/// 可以在本地调试/预览时换后端。
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://www.nognor.com',
);

/// GitHub 登录完成后系统浏览器跳回 App 的地址，必须与后端白名单一致。
const String githubRedirectUri = 'nognorapp://auth';

const int pageSize = 8;

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl.replaceFirst(RegExp(r'/+$'), ''),
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 12),
      responseType: ResponseType.json,
      headers: <String, String>{'Accept': 'application/json'},
    ),
  );
  ref.onDispose(() => dio.close(force: true));
  return dio;
});

/// 文章只读打包资源，不走网络。
final repositoryProvider = Provider<PostRepository>(
  (ref) => LocalPostRepository(),
);

final blogApiProvider = Provider<BlogApi>(
  (ref) => BlogApi(dio: ref.watch(dioProvider)),
);

/// 登录会话存哪。
///
/// 抽成接口是为了测试能换内存实现——widget test 里没有系统安全存储插件。
abstract interface class SessionStore {
  Future<AuthSession?> read();
  Future<void> save(AuthSession session);
  Future<void> clear();
}

/// token + 用户信息放系统安全存储（Android Keystore / Keychain）。
class SecureSessionStore implements SessionStore {
  const SecureSessionStore([
    this._storage = const FlutterSecureStorage(),
  ]);

  final FlutterSecureStorage _storage;

  static const _sessionKey = 'nognor.session';

  @override
  Future<AuthSession?> read() async {
    final raw = await _storage.read(key: _sessionKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return AuthSession.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(AuthSession session) =>
      _storage.write(key: _sessionKey, value: jsonEncode(session.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _sessionKey);
}

final sessionStoreProvider = Provider<SessionStore>(
  (ref) => const SecureSessionStore(),
);

/// 本地偏好：只放深浅色。登录态不放这里（见 [SessionStore]）。
class LocalStore {
  static const _themeKey = 'ui.theme_mode';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String?> readThemeMode() async => (await _prefs).getString(_themeKey);
  Future<void> saveThemeMode(String value) async =>
      (await _prefs).setString(_themeKey, value);
}

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

// ---------------------------------------------------------------- 列表筛选
/// 列表的筛选条件。与"数据"分开，是为了让改分类/改标签/改关键字只触发一次查询。
class FeedQuery {
  const FeedQuery({this.category, this.tag, this.keyword = ''});

  final String? category;
  final String? tag;
  final String keyword;

  bool get hasFilter =>
      (category != null && category!.isNotEmpty) ||
      (tag != null && tag!.isNotEmpty) ||
      keyword.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is FeedQuery &&
      other.category == category &&
      other.tag == tag &&
      other.keyword == keyword;

  @override
  int get hashCode => Object.hash(category, tag, keyword);
}

class FeedQueryController extends Notifier<FeedQuery> {
  @override
  FeedQuery build() => const FeedQuery();

  void selectCategory(String? slug) {
    if (state.category == slug) {
      return;
    }
    state = FeedQuery(category: slug, tag: state.tag, keyword: state.keyword);
  }

  void selectTag(String? tag) {
    if (state.tag == tag) {
      return;
    }
    state = FeedQuery(category: state.category, tag: tag, keyword: state.keyword);
  }

  void search(String keyword) {
    if (state.keyword == keyword) {
      return;
    }
    state = FeedQuery(category: state.category, tag: state.tag, keyword: keyword);
  }

  void clearSearch() => search('');

  void clearAll() => state = const FeedQuery();
}

final feedQueryProvider = NotifierProvider<FeedQueryController, FeedQuery>(
  FeedQueryController.new,
);

class PostFeed {
  const PostFeed({
    required this.items,
    required this.total,
    required this.page,
    required this.pageCount,
  });

  final List<PostSummary> items;
  final int total;
  final int page;
  final int pageCount;
}

class PostsController extends AsyncNotifier<PostFeed> {
  @override
  Future<PostFeed> build() async {
    final query = ref.watch(feedQueryProvider);
    return _fetch(1, query);
  }

  Future<PostFeed> _fetch(int page, FeedQuery query) async {
    final repository = ref.read(repositoryProvider);
    final result = await repository.fetchPosts(
      page: page,
      pageSize: pageSize,
      category: query.category,
      tag: query.tag,
      keyword: query.keyword,
    );
    return PostFeed(
      items: result.items,
      total: result.total,
      page: result.page,
      pageCount: result.pageCount,
    );
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  /// 翻页只换列表数据，不清空当前页（否则会闪一屏骨架）。
  Future<void> goToPage(int page) async {
    final current = state.value;
    if (current == null ||
        page < 1 ||
        page > current.pageCount ||
        page == current.page) {
      return;
    }
    final query = ref.read(feedQueryProvider);
    state = AsyncData(await _fetch(page, query));
  }
}

final postsProvider = AsyncNotifierProvider<PostsController, PostFeed>(
  PostsController.new,
);

final postDetailProvider = FutureProvider.family<Post, String>((ref, slug) {
  final repository = ref.watch(repositoryProvider);
  return repository.fetchPost(slug);
});

// ---------------------------------------------------------------- 标签
final tagsProvider = FutureProvider<List<TagCount>>((ref) async {
  return ref.watch(repositoryProvider).tags();
});

// ---------------------------------------------------------------- 登录态
class AuthState {
  const AuthState({this.user, this.token, this.error});

  const AuthState.loggedOut() : user = null, token = null, error = null;

  final AuthUser? user;
  final String? token;

  /// 最近一次登录失败的原因，展示在「我的」页；登录成功后清空。
  final String? error;

  bool get isLoggedIn => user != null && token != null;
}

class AuthController extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    final store = ref.watch(sessionStoreProvider);
    final saved = await store.read();
    if (saved == null) {
      return const AuthState.loggedOut();
    }
    // 先信任本地会话让界面立刻可用，再向 /auth/me 校验一次：
    // 只有服务端明确说 401（过期/用户已删）才清；网络不通不踢人，
    // 真正写评论时后端若返回 401，评论控制器会再触发一次登录失效处理。
    unawaited(_verify(saved));
    return AuthState(token: saved.token, user: saved.user);
  }

  Future<void> _verify(AuthSession saved) async {
    try {
      final user = await ref.read(blogApiProvider).me(saved.token);
      final next = AuthSession(token: saved.token, user: user);
      await ref.read(sessionStoreProvider).save(next);
      if (ref.mounted) {
        state = AsyncData(AuthState(token: next.token, user: next.user));
      }
    } on AppException catch (e) {
      if (e.kind == AppErrorKind.unauthorized) {
        await _forget();
      }
    } catch (_) {
      // 网络抖动：保留本地登录态。
    }
  }

  Future<void> _forget() async {
    await ref.read(sessionStoreProvider).clear();
    if (ref.mounted) {
      state = const AsyncData(AuthState.loggedOut());
    }
  }

  /// 打开系统浏览器去 GitHub 登录；登录完成后浏览器会跳回 `nognorapp://auth`。
  Future<bool> beginGithubLogin() async {
    final uri = Uri.parse(
      '$apiBaseUrl/api/auth/github/login',
    ).replace(queryParameters: <String, String>{'redirect_uri': githubRedirectUri});
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// 深链拿到的 code 换会话。
  Future<void> completeLogin(String code) async {
    final current = state.value ?? const AuthState.loggedOut();
    try {
      final session = await ref.read(blogApiProvider).exchangeCode(code);
      await ref.read(sessionStoreProvider).save(session);
      if (ref.mounted) {
        state = AsyncData(
          AuthState(token: session.token, user: session.user),
        );
      }
    } on AppException catch (e) {
      if (ref.mounted) {
        state = AsyncData(
          AuthState(user: current.user, token: current.token, error: e.userMessage),
        );
      }
    } catch (_) {
      if (ref.mounted) {
        state = AsyncData(
          AuthState(user: current.user, token: current.token, error: '登录失败了，请再试一次。'),
        );
      }
    }
  }

  Future<void> logout() => _forget();
}

final authProvider = AsyncNotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// 便捷读取：未登录时返回 loggedOut。
AuthState authStateOf(WidgetRef ref) =>
    ref.watch(authProvider).value ?? const AuthState.loggedOut();

// ---------------------------------------------------------------- 评论
/// 一篇的评论列表 + 乐观增删。
///
/// 增：先把临时评论（pending）上屏，服务端确认后替换成真 id；
/// 失败就把它撤掉并把错误抛回给 UI 恢复草稿。
class CommentsController extends AsyncNotifier<List<Comment>> {
  CommentsController(this.postSlug);

  final String postSlug;

  @override
  Future<List<Comment>> build() {
    return ref.read(blogApiProvider).comments(postSlug);
  }

  List<Comment> get _list => state.value ?? const <Comment>[];

  Future<void> add(String body) async {
    final auth = ref.read(authProvider).value ?? const AuthState.loggedOut();
    final token = auth.token;
    final user = auth.user;
    if (token == null || user == null) {
      throw StateError('未登录');
    }
    final trimmed = body.trim();
    final clientId = _newClientId();
    final optimistic = Comment(
      id: 'tmp-$clientId',
      postSlug: postSlug,
      authorId: user.id,
      authorName: user.displayName,
      body: trimmed,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      clientId: clientId,
      pending: true,
    );
    state = AsyncData(<Comment>[optimistic, ..._list]);
    try {
      final saved = await ref.read(blogApiProvider).addComment(
        postSlug: postSlug,
        body: trimmed,
        clientId: clientId,
        token: token,
      );
      final rest = _list.where((c) => c.id != optimistic.id);
      state = AsyncData(<Comment>[saved, ...rest]);
    } catch (e) {
      final rest = _list.where((c) => c.id != optimistic.id);
      state = AsyncData(rest.toList(growable: false));
      _expireIfUnauthorized(e);
      rethrow;
    }
  }

  Future<void> remove(Comment target) async {
    final auth = ref.read(authProvider).value ?? const AuthState.loggedOut();
    final token = auth.token;
    if (token == null) {
      throw StateError('未登录');
    }
    final before = _list;
    state = AsyncData(
      before.where((c) => c.id != target.id).toList(growable: false),
    );
    try {
      await ref.read(blogApiProvider).deleteComment(id: target.id, token: token);
    } catch (e) {
      state = AsyncData(before);
      _expireIfUnauthorized(e);
      rethrow;
    }
  }

  void _expireIfUnauthorized(Object error) {
    if (error is AppException && error.kind == AppErrorKind.unauthorized) {
      unawaited(ref.read(authProvider.notifier).logout());
    }
  }

  static String _newClientId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final random = Random().nextInt(1 << 32).toRadixString(16).padLeft(8, '0');
    return 'app-$now-$random';
  }
}

final commentsProvider =
    AsyncNotifierProvider.family<CommentsController, List<Comment>, String>(
      CommentsController.new,
    );

// ---------------------------------------------------------------- 深浅色
/// 深浅色。Web 端是「浅色模式」按钮，这里做成三态循环，默认跟随系统。
/// 会落盘，下次打开保持上次的选择。
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _restore();
    return ThemeMode.system;
  }

  Future<void> _restore() async {
    final saved = await ref.read(localStoreProvider).readThemeMode();
    if (saved == null) {
      return;
    }
    final mode = switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    if (mode != state) {
      state = mode;
    }
  }

  void toggle() {
    state = switch (state) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    final value = switch (state) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    ref.read(localStoreProvider).saveThemeMode(value);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

// ---------------------------------------------------------------- 底部导航
/// 当前选中的 Tab。放这里是为了让「首页 → 全部文章」这种跳转能切 Tab。
final selectedTabProvider = NotifierProvider<SelectedTabController, int>(
  SelectedTabController.new,
);

class SelectedTabController extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) => state = index;
}
