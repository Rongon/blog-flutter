import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_exception.dart';
import '../../state/providers.dart';
import '../theme.dart';
import '../widgets/section_header.dart';

/// 我的：登录状态 + 深浅色切换。
/// 登录打的是自己写的 Flask 接口（注册 / 登录 / 退出），token 存在本机。
class MinePage extends ConsumerWidget {
  const MinePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    final auth = ref.watch(authProvider).value;
    final mode = ref.watch(themeModeProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: <Widget>[
        Text('我的', style: text.displaySmall?.copyWith(fontSize: 30)),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.paperAlt,
                border: Border.all(color: c.rule),
                shape: BoxShape.circle,
              ),
              child: Text(
                auth?.isLoggedIn == true
                    ? auth!.user!.nickname.characters.first.toUpperCase()
                    : '?',
                style: text.titleMedium,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    auth?.isLoggedIn == true ? auth!.user!.nickname : '未登录',
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    auth?.isLoggedIn == true ? '已登录 · 可以留言' : '登录后可留言',
                    style: text.labelSmall,
                  ),
                ],
              ),
            ),
            if (auth?.isLoggedIn == true)
              OutlinedButton(
                onPressed: () => ref.read(authProvider.notifier).logout(),
                child: const Text('退出'),
              )
            else
              FilledButton(
                onPressed: () => _showLoginSheet(context, ref),
                child: const Text('登录'),
              ),
          ],
        ),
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
          subtitle: Text(ApiEndpoint.current, style: text.labelSmall),
          trailing: const Icon(Icons.chevron_right, size: 18),
          onTap: () => _showEndpointDialog(context, ref),
        ),
        const Rule(),
        const SectionHeader(title: '关于这个站'),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Flutter 端与 Web 端同一份内容：文章、项目、留言都存在自己的 SQL Server 里，'
            '登录与留言走 Flask 接口。',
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

  Future<void> _showEndpointDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (context) => const _EndpointDialog(),
    );
  }

  Future<void> _showLoginSheet(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (context) => const _LoginDialog(),
    );
  }
}

class _LoginDialog extends ConsumerStatefulWidget {
  const _LoginDialog();

  @override
  ConsumerState<_LoginDialog> createState() => _LoginDialogState();
}

class _LoginDialogState extends ConsumerState<_LoginDialog> {
  final TextEditingController _nickname = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _registerMode = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nickname.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final nickname = _nickname.text.trim();
    final password = _password.text;
    if (nickname.isEmpty || password.isEmpty) {
      setState(() => _error = '昵称和密码都要填');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = '密码至少 6 位');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = ref.read(authProvider.notifier);
      if (_registerMode) {
        await auth.register(nickname, password);
      } else {
        await auth.login(nickname, password);
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is AppException ? error.userMessage : '登录失败，稍后再试';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);

    return AlertDialog(
      backgroundColor: c.paper,
      title: Text(_registerMode ? '注册' : '登录'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _nickname,
            autofocus: true,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: '昵称'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(hintText: '密码（至少 6 位）'),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: text.labelSmall?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 12),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                      _registerMode = !_registerMode;
                      _error = null;
                    }),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(_registerMode ? '已有账号？去登录' : '没有账号？注册一个'),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? '请稍候…' : (_registerMode ? '注册并登录' : '登录')),
        ),
      ],
    );
  }
}

/// 改后端地址：手机上 127.0.0.1 指向手机自己，必须填电脑的局域网 IP。
class _EndpointDialog extends ConsumerStatefulWidget {
  const _EndpointDialog();

  @override
  ConsumerState<_EndpointDialog> createState() => _EndpointDialogState();
}

class _EndpointDialogState extends ConsumerState<_EndpointDialog> {
  late final TextEditingController _url =
      TextEditingController(text: ApiEndpoint.current);
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _url.text.trim().replaceAll(RegExp(r'/+$'), '');
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      setState(() => _error = '要以 http:// 开头，例如 http://192.168.3.11:5000');
      return;
    }
    ApiEndpoint.current = value;
    await ref.read(localStoreProvider).writeApiBase(value);
    // 地址变了，已缓存的数据都作废，重新拉一遍。
    ref.invalidate(postsProvider);
    ref.invalidate(tagsProvider);
    ref.invalidate(authProvider);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('服务端地址'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '手机上的 127.0.0.1 指手机自己，要填电脑的局域网 IP。'
            '电脑上跑 ipconfig 看 IPv4 地址。',
            style: text.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _url,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'http://192.168.3.11:5000'),
            onSubmitted: (_) => _save(),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_error!, style: text.bodySmall?.copyWith(color: Colors.red)),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _save, child: const Text('保存')),
      ],
    );
  }
}
