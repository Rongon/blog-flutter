import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_exception.dart';
import '../../models/comment.dart';
import '../../models/post.dart';
import '../../state/providers.dart';
import '../theme.dart';
import '../widgets/cover_view.dart';
import '../widgets/state_views.dart';

/// 文章详情：封面、标题、摘要、正文、留言。
/// 点赞/浏览在 Web 端是真实数据，这里演示库里没有真实互动，
/// 与其显示编造的数字，不如不显示。
class DetailPage extends ConsumerWidget {
  const DetailPage({super.key, required this.postId});

  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    final detail = ref.watch(postDetailProvider(postId));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('文章', style: text.labelSmall),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Rule(),
        ),
      ),
      body: detail.when(
        loading: () => Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: c.muted),
          ),
        ),
        error: (error, stack) => ErrorView(
          message: error is AppException ? error.userMessage : '文章加载失败',
          onRetry: () => ref.invalidate(postDetailProvider(postId)),
        ),
        data: (post) => _Article(post: post, postId: postId),
      ),
    );
  }
}

class _Article extends StatelessWidget {
  const _Article({required this.post, required this.postId});

  final Post post;
  final int postId;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 3 / 2,
            child: CoverView(
              rawUrl: post.coverUrl,
              height: double.infinity,
              width: double.infinity,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${post.category.name} · ${_formatDate(post.publishedAt)} · ${post.readingMinutes} 分钟',
                  style: text.labelSmall?.copyWith(color: c.accent),
                ),
                const SizedBox(height: 10),
                Text(post.title, style: text.displaySmall),
                const SizedBox(height: 12),
                Text(
                  post.summary,
                  style: text.bodyMedium?.copyWith(color: c.muted),
                ),
                if (post.tags.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    post.tags.join('  ·  '),
                    style: text.labelSmall?.copyWith(color: c.muted),
                  ),
                ],
                const SizedBox(height: 18),
                Rule(thickness: 1.5),
                const SizedBox(height: 18),
                for (final paragraph in post.paragraphs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(paragraph, style: text.bodyMedium),
                  ),
                Rule(),
                const SizedBox(height: 14),
                CommentSection(postId: postId),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 留言区：读公开，写要登录。
class CommentSection extends ConsumerStatefulWidget {
  const CommentSection({super.key, required this.postId});

  final int postId;

  @override
  ConsumerState<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends ConsumerState<CommentSection> {
  final TextEditingController _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _sending) {
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(commentComposerProvider)
          .submit(postId: widget.postId, content: content);
      _controller.clear();
      if (mounted) {
        FocusScope.of(context).unfocus();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is AppException ? error.userMessage : '留言失败，稍后再试';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    final auth = ref.watch(authProvider).value;
    final comments = ref.watch(commentsProvider(widget.postId));
    final loggedIn = auth?.isLoggedIn ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('留言', style: text.titleMedium),
        const SizedBox(height: 10),
        comments.when(
          loading: () => Text('加载中…', style: text.labelSmall),
          error: (error, stack) => Text(
            '留言加载失败',
            style: text.labelSmall?.copyWith(color: c.muted),
          ),
          data: (list) {
            if (list.isEmpty) {
              return Text(
                '还没有留言。',
                style: text.labelSmall?.copyWith(color: c.muted),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final comment in list) _CommentTile(comment: comment),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        if (loggedIn) ...<Widget>[
          TextField(
            controller: _controller,
            maxLines: 3,
            maxLength: 300,
            decoration: InputDecoration(
              hintText: '说点什么…',
              counterStyle: text.labelSmall,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _sending ? null : _submit,
              child: Text(_sending ? '发送中…' : '发表留言'),
            ),
          ),
        ] else
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '登录之后才能留言。',
                  style: text.labelSmall?.copyWith(color: c.muted),
                ),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(selectedTabProvider.notifier).select(4),
                child: const Text('去登录'),
              ),
            ],
          ),
      ],
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment});

  final Comment comment;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(comment.nickname, style: text.labelSmall?.copyWith(color: c.accent)),
              const SizedBox(width: 8),
              Text(_shortDate(comment.createdAt), style: text.labelSmall),
            ],
          ),
          const SizedBox(height: 4),
          Text(comment.content, style: text.bodySmall),
        ],
      ),
    );
  }
}

/// 后端给的是 "2026-12-07 13:30:00"，列表里只要日期。
String _shortDate(String raw) =>
    raw.length >= 10 ? raw.substring(0, 10) : raw;

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}
