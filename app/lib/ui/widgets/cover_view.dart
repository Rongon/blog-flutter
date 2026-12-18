import 'package:material_ui/material_ui.dart';

import '../../data/cover_url.dart';
import '../theme.dart';

/// 封面组件：所有图片都必须经过 [resolveCover] 的白名单。
/// 任何一处直接用 Image.network(raw) 都算绕过安全边界，评审时按缺陷处理。
class CoverView extends StatelessWidget {
  const CoverView({
    super.key,
    required this.rawUrl,
    this.height = 96,
    this.width,
    this.fit = BoxFit.cover,
  });

  final String rawUrl;
  final double height;
  final double? width;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final source = resolveCover(rawUrl);
    return SizedBox(
      width: width,
      height: height,
      child: switch (source) {
        AssetCover(:final path) => Image.asset(
          path,
          fit: fit,
          errorBuilder: (context, error, stack) => const _CoverPlaceholder(),
        ),
        NetworkCover(:final url) => Image.network(
          url,
          fit: fit,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : const _CoverPlaceholder(),
          errorBuilder: (context, error, stack) => const _CoverPlaceholder(),
        ),
        MissingCover() => const _CoverPlaceholder(),
      },
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: blogColors(context).paperAlt,
      alignment: Alignment.center,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: blogColors(context).muted,
      ),
    );
  }
}
