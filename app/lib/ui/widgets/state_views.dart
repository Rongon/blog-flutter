import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// 骨架屏：加载中不要给一个转圈，给"内容马上就来"的形状。
class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key, this.rows = 5});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: rows,
      separatorBuilder: (context, index) => const Rule(),
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _Bar(width: 90, height: 10),
                  const SizedBox(height: 10),
                  _Bar(width: double.infinity, height: 18),
                  const SizedBox(height: 6),
                  _Bar(width: 220, height: 18),
                  const SizedBox(height: 10),
                  _Bar(width: double.infinity, height: 10),
                  const SizedBox(height: 6),
                  _Bar(width: 160, height: 10),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _Bar(width: 96, height: 96),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: blogColors(context).paperAlt,
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.wifi_off_outlined,
              size: 32,
              color: blogColors(context).muted,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onRetry, child: const Text('重试')),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: blogColors(context).muted),
        ),
      ),
    );
  }
}

/// 离线提示：不阻断操作，只说明现在看的是什么数据。
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: blogColors(context).paperAlt,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.cloud_off_outlined,
            size: 14,
            color: blogColors(context).muted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '后端不可达，当前展示的是本地兜底数据',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}
