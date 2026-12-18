import 'package:material_ui/material_ui.dart';

import '../../models/post.dart';
import '../theme.dart';
import 'cover_view.dart';

class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post, required this.onTap});

  final PostSummary post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        post.category.name,
                        style: text.labelSmall?.copyWith(color: c.accent),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_formatDate(post.publishedAt)} · ${post.readingMinutes} 分钟',
                          style: text.labelSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(post.title, style: text.titleLarge, maxLines: 3),
                  const SizedBox(height: 6),
                  Text(
                    post.summary,
                    style: text.bodySmall?.copyWith(height: 1.6),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (post.tags.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      post.tags.join('  ·  '),
                      style: text.labelSmall?.copyWith(color: c.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            // 封面是 3:2 的图，缩略图也用 3:2，别用正方形去裁它。
            SizedBox(
              width: 120,
              height: 80,
              child: CoverView(
                rawUrl: post.coverUrl,
                width: 120,
                height: 80,
                fit: BoxFit.cover,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}
