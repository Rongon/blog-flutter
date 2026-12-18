import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'state/providers.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await bootstrapApiBase();
  runApp(const ProviderScope(child: BlogApp()));
}

class BlogApp extends ConsumerWidget {
  const BlogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: '技术博客',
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
