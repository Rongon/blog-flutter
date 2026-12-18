import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_exception.dart';
import '../../models/post.dart';
import '../../state/providers.dart';
import '../theme.dart';
import '../widgets/post_card.dart';
import '../widgets/state_views.dart';
import 'detail_page.dart';

/// 分类顺序照搬 Web 端：技术 → 旅行 → 行业观察。
const List<({String? slug, String name})> _categories =
    <({String? slug, String name})>[
      (slug: null, name: '全部'),
      (slug: 'tech', name: '技术'),
      (slug: 'travel', name: '旅行'),
      (slug: 'industry', name: '行业观察'),
    ];

/// 文章页：搜索 + 分类 + 标签 + 分页，与 Web 端一致。
class ArticlesPage extends ConsumerStatefulWidget {
  const ArticlesPage({super.key});

  @override
  ConsumerState<ArticlesPage> createState() => _ArticlesPageState();
}

class _ArticlesPageState extends ConsumerState<ArticlesPage> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// 输入 300ms 才查询——和 Web 端同一个节奏，避免每敲一个字打一次接口。
  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      ref.read(feedQueryProvider.notifier).search(value.trim());
    });
  }

  void _clearAll() {
    _debounce?.cancel();
    _controller.clear();
    ref.read(feedQueryProvider.notifier).clearAll();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    final query = ref.watch(feedQueryProvider);
    final feed = ref.watch(postsProvider);
    final tags = ref.watch(tagsProvider).value ?? const <TagCount>[];
    final paging = ref.watch(pagingProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('技术博客', style: text.displaySmall?.copyWith(fontSize: 30)),
              const SizedBox(height: 4),
              Text('FLUTTER · FLASK · SQL SERVER 演示', style: text.labelSmall),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: '搜标题、摘要或标签…',
              prefixIcon: Icon(Icons.search, size: 18, color: c.muted),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () {
                        _debounce?.cancel();
                        _controller.clear();
                        ref.read(feedQueryProvider.notifier).clearSearch();
                      },
                    ),
            ),
            onChanged: _onChanged,
            onSubmitted: (value) {
              _debounce?.cancel();
              ref.read(feedQueryProvider.notifier).search(value.trim());
            },
          ),
        ),
        const SizedBox(height: 10),
        // 分类：窄屏时换行，保证分类一屏看全，不用横滑。
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final category in _categories)
                ChoiceChip(
                  label: Text(category.name),
                  selected: query.category == category.slug,
                  showCheckmark: false,
                  onSelected: (_) => ref
                      .read(feedQueryProvider.notifier)
                      .selectCategory(category.slug),
                ),
            ],
          ),
        ),
        if (tags.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: <Widget>[
                for (final tag in tags)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text('${tag.name} ${tag.postCount}'),
                      selected: query.tag == tag.name,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      labelStyle: text.labelSmall,
                      onSelected: (selected) => ref
                          .read(feedQueryProvider.notifier)
                          .selectTag(selected ? tag.name : null),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: feed.when(
            loading: () => const FeedSkeleton(),
            error: (error, stack) => ErrorView(
              message: error is AppException ? error.userMessage : '文章加载失败',
              onRetry: () => ref.invalidate(postsProvider),
            ),
            data: (data) {
              return RefreshIndicator(
                onRefresh: () => ref.read(postsProvider.notifier).refresh(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text('共 ${data.total} 篇', style: text.labelSmall),
                        const Spacer(),
                        if (query.hasFilter)
                          TextButton(
                            onPressed: _clearAll,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('清除全部筛选'),
                          ),
                      ],
                    ),
                    if (data.offline) const OfflineBanner(),
                    if (data.notice != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          data.notice!,
                          style: text.labelSmall?.copyWith(color: c.muted),
                        ),
                      ),
                    if (data.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: EmptyView(message: '没有匹配的文章。试试 清除全部筛选。'),
                      )
                    else
                      for (var i = 0; i < data.items.length; i++)
                        Column(
                          children: <Widget>[
                            if (i > 0) const Rule(),
                            PostCard(
                              post: data.items[i],
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      DetailPage(postId: data.items[i].id),
                                ),
                              ),
                            ),
                          ],
                        ),
                    if (data.pageCount > 1) ...<Widget>[
                      const SizedBox(height: 20),
                      const Rule(),
                      const SizedBox(height: 8),
                      _Pagination(
                        page: data.page,
                        pageCount: data.pageCount,
                        busy: paging,
                        onSelect: (page) =>
                            ref.read(postsProvider.notifier).goToPage(page),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 页码：上一页 / 1 2 3 … / 下一页。页数不多，全列出来比省略号好点。
class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.page,
    required this.pageCount,
    required this.busy,
    required this.onSelect,
  });

  final int page;
  final int pageCount;
  final bool busy;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        IconButton(
          onPressed: page > 1 ? () => onSelect(page - 1) : null,
          icon: const Icon(Icons.chevron_left, size: 20),
          tooltip: '上一页',
        ),
        for (var i = 1; i <= pageCount; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              onTap: i == page ? null : () => onSelect(i),
              child: Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == page ? c.ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '$i',
                  style: text.labelSmall?.copyWith(
                    color: i == page ? c.paper : c.ink,
                  ),
                ),
              ),
            ),
          ),
        if (busy)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 1.5),
            ),
          ),
        IconButton(
          onPressed: page < pageCount && !busy ? () => onSelect(page + 1) : null,
          icon: const Icon(Icons.chevron_right, size: 20),
          tooltip: '下一页',
        ),
      ],
    );
  }
}
