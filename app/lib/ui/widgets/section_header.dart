import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// 版块标题：左右一条细线，中间是字——报纸的栏目标题就是这个样子。
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});

  final String title;

  /// 右侧的小链接，例如「全部文章 →」。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = blogColors(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          Container(width: 3, height: 14, color: c.ink),
          const SizedBox(width: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 15, letterSpacing: 0.5),
          ),
          const SizedBox(width: 12),
          Expanded(child: Rule()),
          if (trailing != null) ...<Widget>[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}
