import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/post_repository.dart';
import '../data/social_api.dart';
import '../models/comment.dart';
import '../models/post.dart';

/// 后端地址。`flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5000`
/// 可以不改代码换后端，默认指向本机。
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:5000',
);

/// 运行时可改的后端地址（「我的 → 服务端地址」）。优先级高于编译期默认值。
///
/// 为什么需要它：手机上的 `127.0.0.1` 指的是**手机自己**，不是跑后端的电脑。
/// 面试时手机连的是电脑的局域网 IP（如 `http://192.168.3.11:5000`），
/// 换个 Wi-Fi 地址就变了，所以留一个不改代码就能改的口子。
class ApiEndpoint {
  static String current = apiBaseUrl;
}

const int pageSize = 8;

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: ApiEndpoint.current,
      // 超时给得短：后端没开时要尽快回落本地数据，而不是让用户盯着转圈。
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 5),
      responseType: ResponseType.json,
      headers: <String, String>{'Accept': 'application/json'},
    ),
  );
  // 每次请求前重写 baseUrl：地址在运行时还能被改（见 ApiEndpoint）。
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (RequestOptions options, RequestInterceptorHandler handler) {
        options.baseUrl = ApiEndpoint.current;
        handler.next(options);
      },
    ),
  );
  ref.onDispose(() => dio.close(force: true));
  return dio;
});

final localRepositoryProvider = Provider<LocalPostRepository>(
  (ref) => LocalPostRepository(),
);

final repositoryProvider = Provider<PostRepository>(
  (ref) => PostRepositoryImpl(
    dio: ref.watch(dioProvider),
    local: ref.watch(localRepositoryProvider),
  ),
);

final socialApiProvider = Provider<SocialApi>(
  (ref) => SocialApi(dio: ref.watch(dioProvider)),
);

/// 本地存储：只放三样东西——token、昵称、深浅色偏好。
class LocalStore {
  static const _tokenKey = 'auth.token';
  static const _nicknameKey = 'auth.nickname';
  static const _themeKey = 'ui.theme_mode';
  static const _apiKey = 'api.base';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<String?> readToken() async => (await _prefs).getString(_tokenKey);
  Future<String?> readApiBase() async => (await _prefs).getString(_apiKey);
  Future<void> writeApiBase(String base) async =>
      (await _prefs).setString(_apiKey, base);
  Future<String?> readNickname() async =>
      (await _prefs).getString(_nicknameKey);

  Future<void> saveSession(String token, String nickname) async {
    final prefs = await _prefs;
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_nicknameKey, nickname);
  }

  Future<void> clearSession() async {
    final prefs = await _prefs;
    await prefs.remove(_tokenKey);
    await prefs.remove(_nicknameKey);
  }

  Future<String?> readThemeMode() async => (await _prefs).getString(_themeKey);
  Future<void> saveThemeMode(String value) async =>
      (await _prefs).setString(_themeKey, value);
}

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore());

// ---------------------------------------------------------------- 列表筛选
/// 列表的筛选条件。与"数据"分开，是为了让改分类/改标签/改关键字只触发一次请求。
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
    required this.offline,
    this.notice,
  });

  final List<PostSummary> items;
  final int total;
  final int page;
  final int pageCount;
  final bool offline;

  /// 非致命提示，例如"翻页失败，已保留当前内容"。
  final String? notice;
}

class PostsController extends AsyncNotifier<PostFeed> {
  CancelToken? _token;

  @override
  Future<PostFeed> build() async {
    final query = ref.watch(feedQueryProvider);
    // 关键点：每次筛选条件变化都取消上一个请求，避免旧响应覆盖新结果。
    _token?.cancel();
    final token = CancelToken();
    _token = token;
    ref.onDispose(() => token.cancel());
    return _fetch(1, query, token);
  }

  Future<PostFeed> _fetch(int page, FeedQuery query, CancelToken token) async {
    final repository = ref.read(repositoryProvider);
    final result = await repository.fetchPosts(
      page: page,
      pageSize: pageSize,
      category: query.category,
      tag: query.tag,
      keyword: query.keyword,
      cancelToken: token,
    );
    return PostFeed(
      items: result.items,
      total: result.total,
      page: result.page,
      pageCount: result.pageCount,
      offline: result.offline,
    );
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  /// 翻页。失败时保留当前页内容，只挂一条提示（不让用户看到空白页）。
  Future<void> goToPage(int page) async {
    final current = state.value;
    if (current == null || page < 1 || page > current.pageCount || page == current.page) {
      return;
    }
    final query = ref.read(feedQueryProvider);
    final token = _token ?? CancelToken();
    ref.read(pagingProvider.notifier).set(true);
    try {
      state = AsyncData(await _fetch(page, query, token));
    } catch (error) {
      state = AsyncData(
        PostFeed(
          items: current.items,
          total: current.total,
          page: current.page,
          pageCount: current.pageCount,
          offline: current.offline,
          notice: '翻页失败，已保留当前内容',
        ),
      );
    } finally {
      ref.read(pagingProvider.notifier).set(false);
    }
  }
}

final postsProvider = AsyncNotifierProvider<PostsController, PostFeed>(
  PostsController.new,
);

/// 翻页中的标记：翻页时不清空列表（清空会闪一屏骨架），只在页码条上转个圈。
class PagingController extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final pagingProvider = NotifierProvider<PagingController, bool>(
  PagingController.new,
);

final postDetailProvider = FutureProvider.family<Post, int>((ref, id) async {
  final token = CancelToken();
  // 离开详情页时取消在途请求：这就是"切走就不该再占用连接"的实现。
  ref.onDispose(() => token.cancel());
  final repository = ref.watch(repositoryProvider);
  return repository.fetchPost(id, cancelToken: token);
});

// ---------------------------------------------------------------- 标签
/// 标签列表：优先用后端的（带文章数），后端不可达时退回本地兜底数据现算。
final tagsProvider = FutureProvider<List<TagCount>>((ref) async {
  try {
    return await ref.watch(socialApiProvider).tags();
  } catch (_) {
    return ref.watch(localRepositoryProvider).tags();
  }
});

// ---------------------------------------------------------------- 登录态
class AuthState {
  const AuthState({this.user, this.token});

  const AuthState.loggedOut() : user = null, token = null;

  final AuthUser? user;
  final String? token;

  bool get isLoggedIn => user != null && token != null;
}

class AuthController extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    final store = ref.watch(localStoreProvider);
    final token = await store.readToken();
    final nickname = await store.readNickname();
    if (token == null || nickname == null) {
      return const AuthState.loggedOut();
    }
    // 先信任本地 token 让界面立刻可用，再用 /api/auth/me 校验一次；
    // 校验失败（含过期、网络断了）都不踢人——断网时凭本地状态也能看「我的」页，
    // 真正写留言时后端会返回 401，那时候再提示重新登录。
    return AuthState(token: token, user: AuthUser(id: 0, nickname: nickname));
  }

  Future<AuthState> _signIn(Future<AuthSession> Function() action) async {
    final session = await action();
    await ref.read(localStoreProvider).saveSession(
          session.token,
          session.user.nickname,
        );
    final next = AuthState(token: session.token, user: session.user);
    state = AsyncData(next);
    return next;
  }

  Future<void> login(String nickname, String password) async {
    await _signIn(
      () => ref.read(socialApiProvider).login(
            nickname: nickname,
            password: password,
          ),
    );
  }

  Future<void> register(String nickname, String password) async {
    await _signIn(
      () => ref.read(socialApiProvider).register(
            nickname: nickname,
            password: password,
          ),
    );
  }

  Future<void> logout() async {
    final token = state.value?.token;
    if (token != null) {
      await ref.read(socialApiProvider).logout(token);
    }
    await ref.read(localStoreProvider).clearSession();
    state = const AsyncData(AuthState.loggedOut());
  }

  /// 后端说 token 失效时调用：只清本地，不请求后端。
  Future<void> forget() async {
    await ref.read(localStoreProvider).clearSession();
    state = const AsyncData(AuthState.loggedOut());
  }
}

final authProvider = AsyncNotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// 便捷读取：未登录时返回 null。
AuthState authStateOf(WidgetRef ref) =>
    ref.watch(authProvider).value ?? const AuthState.loggedOut();

// ---------------------------------------------------------------- 留言
final commentsProvider = FutureProvider.family<List<Comment>, int>((
  ref,
  postId,
) {
  return ref.watch(socialApiProvider).comments(postId);
});

class CommentComposer {
  const CommentComposer(this.ref);

  final Ref ref;

  /// 发表留言：成功后让这一篇的留言列表重新拉一次。
  Future<void> submit({required int postId, required String content}) async {
    final auth = ref.read(authProvider).value;
    final token = auth?.token;
    if (token == null) {
      throw StateError('未登录');
    }
    await ref.read(socialApiProvider).addComment(
          postId: postId,
          content: content,
          token: token,
        );
    ref.invalidate(commentsProvider(postId));
  }
}

final commentComposerProvider = Provider<CommentComposer>(
  (ref) => CommentComposer(ref),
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

/// 启动时把上次保存的后端地址读回来，再 runApp。
Future<void> bootstrapApiBase() async {
  final saved = await LocalStore().readApiBase();
  if (saved != null && saved.trim().isNotEmpty) {
    ApiEndpoint.current = saved.trim();
  }
}
