import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';
import '../theme.dart';
import '../widgets/section_header.dart';

/// 我的：GitHub 登录状态 + 深浅色切换。
///
/// 登录：点按钮打开系统浏览器走 GitHub OAuth，登录完成后系统会跳回
/// `nognorapp://auth`，由 main.dart 的深链监听拿 code 换会话。
/// 不再有昵称密码登录，也不再有「改后端地址」——后端地址是编译期常量。
class MinePage extends ConsumerWidget {
  const MinePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    final auth = ref.watch(authProvider).value ?? const AuthState.loggedOut();
    final mode = ref.watch(themeModeProvider);
    final user = auth.user;
    final avatarUrl = user?.avatarUrl;
    final loggedIn = auth.isLoggedIn;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: <Widget>[
        Text('我的', style: text.displaySmall?.copyWith(fontSize: 30)),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            _Avatar(
              avatarUrl: loggedIn ? avatarUrl : null,
              initial: loggedIn
                  ? user!.displayName.characters.first.toUpperCase()
                  : '?',
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    loggedIn ? user!.displayName : '未登录',
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    loggedIn ? '已登录 · 可以评论' : '登录后可评论',
                    style: text.labelSmall,
                  ),
                ],
              ),
            ),
            if (loggedIn)
              OutlinedButton(
                onPressed: () => ref.read(authProvider.notifier).logout(),
                child: const Text('退出'),
              )
            else
              FilledButton(
                onPressed: () => _signIn(context, ref),
                child: const Text('用 GitHub 登录'),
              ),
          ],
        ),
        if (auth.error != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            auth.error!,
            style: text.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: 8),
        const Rule(),
        const SectionHeader(title: '外观'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            mode == ThemeMode.dark ||
                    (mode == ThemeMode.system && _isDark(context))
                ? Icons.dark_mode_outlined
                : Icons.light_mode_outlined,
            color: c.ink,
          ),
          title: const Text('深浅色'),
          subtitle: Text(_modeLabel(mode), style: text.labelSmall),
          trailing: const Icon(Icons.chevron_right, size: 18),
          onTap: () => ref.read(themeModeProvider.notifier).toggle(),
        ),
        const Rule(),
        const SectionHeader(title: '服务端'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.dns_outlined, color: c.ink),
          title: const Text('服务端地址'),
          subtitle: Text(apiBaseUrl, style: text.labelSmall),
        ),
        const Rule(),
        const SectionHeader(title: '关于这个站'),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Flutter 端与 Web 端同一份内容：文章随 App 打包，离线也能读；'
            '登录与评论走同一套 Express + PostgreSQL 接口（www.nognor.com/api）。',
            style: text.bodySmall?.copyWith(color: c.muted, height: 1.7),
          ),
        ),
      ],
    );
  }

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static String _modeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => '跟随系统',
    ThemeMode.light => '浅色',
    ThemeMode.dark => '深色',
  };

  static Future<void> _signIn(BuildContext context, WidgetRef ref) async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('登录只支持 App。')),
      );
      return;
    }
    final ok = await ref.read(authProvider.notifier).beginGithubLogin();
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('没能打开浏览器，稍后再试。')),
      );
    }
  }
}

/// 圆形头像：有 GitHub 头像就加载，加载失败或没有就显示首字母。
class _Avatar extends StatelessWidget {
  const _Avatar({required this.avatarUrl, required this.initial});

  final String? avatarUrl;
  final String initial;

  @override
  Widget build(BuildContext context) {
    final c = blogColors(context);
    final fallback = Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      color: c.paperAlt,
      child: Text(initial, style: Theme.of(context).textTheme.titleMedium),
    );
    final url = avatarUrl;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.rule),
      ),
      child: ClipOval(
        child: url == null || url.isEmpty
            ? fallback
            : Image.network(
                url,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => fallback,
              ),
      ),
    );
  }
}
