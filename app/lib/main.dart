import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'state/providers.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  _listenDeepLinks(container);
  runApp(UncontrolledProviderScope(container: container, child: const BlogApp()));
}

/// 系统浏览器登录完 GitHub 后会跳回 `nognorapp://auth?code=...`。
/// 在这里统一接住，把 code 交给 AuthController 换会话。
void _listenDeepLinks(ProviderContainer container) {
  if (kIsWeb) {
    return;
  }
  final links = AppLinks();

  void handle(Uri uri) {
    if (uri.scheme != 'nognorapp' || uri.host != 'auth') {
      return;
    }
    final code = uri.queryParameters['code'];
    if (code == null || code.isEmpty) {
      return;
    }
    unawaited(container.read(authProvider.notifier).completeLogin(code));
  }

  links
      .getInitialLink()
      .then((uri) {
        if (uri != null) {
          handle(uri);
        }
      }, onError: (_) {});
  links.uriLinkStream.listen(handle, onError: (_) {});
}

class BlogApp extends ConsumerWidget {
  const BlogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Rongon\'s Blog',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: mode,
      // 屏幕宽时别让正文拉成一整条：限制阅读宽度，两侧留白。
      builder: (context, child) {
        if (child == null) {
          return const SizedBox.shrink();
        }
        return ColoredBox(
          color: blogColors(context).paper,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: child,
            ),
          ),
        );
      },
      home: const AppShell(),
    );
  }
}
