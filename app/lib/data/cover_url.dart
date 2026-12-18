// 封面地址白名单：见 data/cover_url.dart

/// 封面图地址白名单。
///
/// 后端返回的 `coverUrl` 是数据，不是代码，但它最终会被交给
/// `Image.network` / `Image.asset` 这类「会按字符串解析协议」的组件。
/// 不校验的写法（AI 生成代码里极常见）会长这样：
///
/// ```dart
/// Image.network(post.coverUrl)  // coverUrl 可能是 file:// 或 javascript: 开头
/// ```
///
/// 在 Web 端，`javascript:` / `file:` 这类 scheme 会进入浏览器解析路径；
/// 一旦这个字段能被外部写入（管理后台、第三方接口、抓来的 RSS），
/// 就变成了可控输入。所以这里做**白名单**，而不是黑名单。
sealed class CoverSource {
  const CoverSource();
}

class AssetCover extends CoverSource {
  const AssetCover(this.path);
  final String path;
}

class NetworkCover extends CoverSource {
  const NetworkCover(this.url);
  final String url;
}

class MissingCover extends CoverSource {
  const MissingCover();
}

/// 只放行两种：应用内 `assets/` 路径、`http(s)` 绝对地址。
/// 其余（`file:`、`javascript:`、`data:`、无 scheme 的怪路径）一律当作没有封面。
CoverSource resolveCover(String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return const MissingCover();
  }

  final uri = Uri.tryParse(value);
  if (uri == null) {
    return const MissingCover();
  }

  if (uri.scheme == 'http' || uri.scheme == 'https') {
    return uri.host.isEmpty ? const MissingCover() : NetworkCover(value);
  }

  // 带 scheme 但不是 http(s) 的，一律拒绝（file / javascript / data / ftp ...）。
  if (uri.scheme.isNotEmpty) {
    return const MissingCover();
  }

  // 应用内资源：必须是 assets/ 下的相对路径，且不能出现 .. 越级。
  if (value.startsWith('assets/') && !value.contains('..')) {
    return AssetCover(value);
  }

  return const MissingCover();
}
