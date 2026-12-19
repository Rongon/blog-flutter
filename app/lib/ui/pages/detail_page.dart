import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/app_exception.dart';
import '../../models/comment.dart';
import '../../models/post.dart';
import '../../state/providers.dart';
import '../theme.dart';
import '../widgets/cover_view.dart';
import '../widgets/state_views.dart';

/// 文章详情：封面、标题、摘要、正文、评论。
/// 点赞/浏览没有真实数据，与其显示编造的数字，不如不显示。
class DetailPage extends ConsumerWidget {
  const DetailPage({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    final detail = ref.watch(postDetailProvider(slug));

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
          onRetry: () => ref.invalidate(postDetailProvider(slug)),
        ),
        data: (post) => _Article(post: post),
      ),
    );
  }
}

class _Article extends StatelessWidget {
  const _Article({required this.post});

  final Post post;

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
                CommentSection(postSlug: post.slug),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 评论区：读公开，写要登录。文案与 web 端 `CommentSection.vue` 对齐。
class CommentSection extends ConsumerStatefulWidget {
  const CommentSection({super.key, required this.postSlug});

  final String postSlug;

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
      await ref.read(commentsProvider(widget.postSlug).notifier).add(content);
      _controller.clear();
      if (mounted) {
        FocusScope.of(context).unfocus();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error is AppException ? error.userMessage : '评论没发出去，稍后再试';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _onSignIn() async {
    if (kIsWeb) {
      _snack('登录只支持 App。');
      return;
    }
    final ok = await ref.read(authProvider.notifier).beginGithubLogin();
    if (!ok && mounted) {
      _snack('没能打开浏览器，稍后再试。');
    }
  }

  Future<void> _confirmDelete(Comment comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('删掉这条评论？删了就找不回来了。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('算了'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删掉'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    try {
      await ref.read(commentsProvider(widget.postSlug).notifier).remove(comment);
    } catch (error) {
      if (mounted) {
        _snack(error is AppException ? error.userMessage : '删除失败了，稍后再试。');
      }
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = blogColors(context);
    final auth = ref.watch(authProvider).value ?? const AuthState.loggedOut();
    final comments = ref.watch(commentsProvider(widget.postSlug));
    final list = comments.value ?? const <Comment>[];
    final myId = auth.user?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text('评论', style: text.titleMedium),
            if (list.isNotEmpty) ...<Widget>[
              const SizedBox(width: 8),
              Text(
                '${list.length}',
                style: text.labelSmall?.copyWith(color: c.muted),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (auth.isLoggedIn) ...<Widget>[
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                const TextSpan(text: '以 '),
                TextSpan(
                  text: auth.user!.displayName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const TextSpan(text: ' 的身份发言'),
              ],
            ),
            style: text.labelSmall?.copyWith(color: c.muted),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            enabled: !_sending,
            maxLines: 4,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: '说点什么…（最多 1000 字）',
              counterStyle: text.labelSmall,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _sending ? null : _submit,
              child: Text(_sending ? '发送中…' : '发表'),
            ),
          ),
          const SizedBox(height: 18),
        ] else ...<Widget>[
          Text(
            '评论需要先登录。',
            style: text.labelSmall?.copyWith(color: c.muted),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _onSignIn,
            child: const Text('用 GitHub 登录'),
          ),
          const SizedBox(height: 18),
        ],
        comments.when(
          loading: () => Text('加载中…', style: text.labelSmall),
          error: (error, stack) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                error is AppException ? error.userMessage : '评论加载失败',
                style: text.labelSmall?.copyWith(color: c.muted),
              ),
              const SizedBox(height: 6),
              OutlinedButton(
                onPressed: () =>
                    ref.invalidate(commentsProvider(widget.postSlug)),
                child: const Text('重试'),
              ),
            ],
          ),
          data: (list) {
            if (list.isEmpty) {
              return Text(
                '还没有评论。第一条留给谁？',
                style: text.labelSmall?.copyWith(color: c.muted),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final comment in list)
                  _CommentTile(
                    comment: comment,
                    canDelete:
                        myId != null &&
                        !comment.pending &&
                        comment.authorId == myId,
                    onDelete: () => _confirmDelete(comment),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.canDelete,
    required this.onDelete,
  });

  final Comment comment;
  final bool canDelete;
  final VoidCallback onDelete;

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
              Text(
                comment.authorName,
                style: text.labelSmall?.copyWith(
                  color: c.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Text('·', style: text.labelSmall),
              const SizedBox(width: 6),
              Text(
                comment.pending ? '发送中…' : _formatTime(comment.createdAt),
                style: text.labelSmall,
              ),
              const Spacer(),
              if (canDelete)
                TextButton(
                  onPressed: onDelete,
                  child: const Text('删除'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(comment.body, style: text.bodySmall),
        ],
      ),
    );
  }
}

/// 与 web 端 `formatTime` 同一套相对时间规则。
String _formatTime(String raw) {
  final then = DateTime.tryParse(raw);
  if (then == null) {
    return '';
  }
  final now = DateTime.now();
  final diff = now.difference(then.toLocal());
  final minutes = diff.inMinutes;
  if (minutes < 1) {
    return '刚刚';
  }
  if (minutes < 60) {
    return '$minutes 分钟前';
  }
  final hours = minutes ~/ 60;
  if (hours < 24) {
    return '$hours 小时前';
  }
  final days = hours ~/ 24;
  if (days < 30) {
    return '$days 天前';
  }
  final d = then.toLocal();
  final month = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$month-$day';
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}
