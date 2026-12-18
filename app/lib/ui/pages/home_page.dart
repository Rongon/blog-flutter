import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/site.dart';
import '../../data/app_exception.dart';
import '../../state/providers.dart';
import '../theme.dart';
import '../widgets/post_card.dart';
import '../widgets/section_header.dart';
import '../widgets/state_views.dart';
import 'detail_page.dart';
import 'project_detail_page.dart';

/// 首页：大标题 + 题图 + 最近写的 + 做过的项目 + 风景图片。
/// 结构照搬 Web 端，只是把「导航」交给了底部 Tab。
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    final feed = ref.watch(postsProvider);

    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(heroTitle, style: text.displaySmall),
              const SizedBox(height: 12),
              Text(
                heroSubtitle,
                style: text.bodyMedium?.copyWith(color: c.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        // 原图是 4:5 的竖图，网页端是按宽幅裁切展示的，这里同样按 2:1 裁。
        AspectRatio(
          aspectRatio: 2,
          child: Image.asset(heroImage, fit: BoxFit.cover),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text(heroCaption, style: text.labelSmall),
        ),

        // 最近写的
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SectionHeader(
            title: '最近写的',
            trailing: _TextLink(
              label: '全部文章 →',
              onTap: () => ref.read(selectedTabProvider.notifier).select(1),
            ),
          ),
        ),
        feed.when(
          loading: () =>
              const SizedBox(height: 240, child: FeedSkeleton(rows: 3)),
          error: (error, stack) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: ErrorView(
              message: error is AppException ? error.userMessage : '文章加载失败',
              onRetry: () => ref.invalidate(postsProvider),
            ),
          ),
          data: (data) {
            final top = data.items.take(8).toList(growable: false);
            return Column(
              children: <Widget>[
                if (data.offline) const OfflineBanner(),
                for (final post in top) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: PostCard(
                      post: post,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DetailPage(postId: post.id),
                        ),
                      ),
                    ),
                  ),
                  if (post != top.last)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Rule(),
                    ),
                ],
              ],
            );
          },
        ),

        // 做过的项目
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SectionHeader(
            title: '做过的项目',
            trailing: _TextLink(
              label: '全部项目 →',
              onTap: () => ref.read(selectedTabProvider.notifier).select(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _ProjectCard(
            project: blogProject,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ProjectDetailPage(project: blogProject),
              ),
            ),
          ),
        ),

        // 风景图片
        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: SectionHeader(title: '风景图片'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: galleryImages.length,
            itemBuilder: (context, index) => GestureDetector(
              onTap: () => _openFullImage(context, galleryImages[index]),
              child: Image.asset(galleryImages[index], fit: BoxFit.cover),
            ),
          ),
        ),
      ],
    );
  }

  void _openFullImage(BuildContext context, String path) {
    showDialog<void>(
      context: context,
      builder: (context) => GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: InteractiveViewer(
          child: Center(child: Image.asset(path, fit: BoxFit.contain)),
        ),
      ),
    );
  }
}

class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: blogColors(context).muted,
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onTap});

  final ProjectEntry project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.rule)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(project.meta, style: text.labelSmall?.copyWith(color: c.accent)),
            const SizedBox(height: 6),
            Text(project.title, style: text.titleLarge),
            const SizedBox(height: 8),
            Text(
              project.description,
              style: text.bodySmall?.copyWith(height: 1.6),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final tech in project.stack)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.paperAlt,
                      border: Border.all(color: c.rule),
                    ),
                    child: Text(tech, style: text.labelSmall),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '看细节 →',
              style: text.labelSmall?.copyWith(color: c.accent),
            ),
          ],
        ),
      ),
    );
  }
}
