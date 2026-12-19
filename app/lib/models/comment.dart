/// 登录态与评论的模型。
///
/// 字段名与后端 `/api/auth/*`、`/api/comments` 的响应一一对应，
/// 不在这里改名字——改名字就该改后端，而不是让模型层对不上。
library;

/// 当前登录的用户（GitHub OAuth 之后由后端返回）。
class AuthUser {
  const AuthUser({
    required this.id,
    required this.login,
    this.name,
    this.avatarUrl,
  });

  /// 后端 users.id，uuid 字符串。
  final String id;

  /// GitHub 登录名。
  final String login;

  /// GitHub 展示名，可能为空。
  final String? name;

  /// GitHub 头像地址，可能为空。
  final String? avatarUrl;

  /// 评论里显示的名字：优先 name，其次 login，最后「匿名」。
  String get displayName {
    final n = name?.trim();
    if (n != null && n.isNotEmpty) {
      return n;
    }
    final l = login.trim();
    return l.isEmpty ? '匿名' : l;
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final login = json['login'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('用户缺少 id');
    }
    if (login is! String || login.isEmpty) {
      throw const FormatException('用户缺少 login');
    }
    return AuthUser(
      id: id,
      login: login,
      name: json['name'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'login': login,
    'name': name,
    'avatarUrl': avatarUrl,
  };
}

/// 登录成功后后端返回的东西：一个 token + 用户信息。
class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final AuthUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final token = json['token'];
    final user = json['user'];
    if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
      throw const FormatException('登录响应格式不正确');
    }
    return AuthSession(token: token, user: AuthUser.fromJson(user));
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'token': token,
    'user': user.toJson(),
  };
}

/// 一条评论。
class Comment {
  const Comment({
    required this.id,
    required this.postSlug,
    required this.authorId,
    required this.authorName,
    required this.body,
    required this.createdAt,
    this.clientId = '',
    this.pending = false,
  });

  /// 后端 id（uuid 字符串）；乐观更新还没确认时是 `tmp-...`。
  final String id;
  final String postSlug;
  final String authorId;
  final String authorName;
  final String body;
  final String createdAt;

  /// 幂等键：重试同一条评论时后端不会再建一条。
  final String clientId;

  /// 乐观更新里「已上屏、还没收到服务端确认」的状态，只影响 UI。
  final bool pending;

  factory Comment.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('评论缺少 id');
    }
    return Comment(
      id: id,
      postSlug: json['postSlug'] as String? ?? '',
      authorId: json['authorId'] as String? ?? '',
      authorName: json['authorName'] as String? ?? '匿名',
      body: json['body'] as String? ?? '',
      createdAt: json['createdAt'] as String? ?? '',
      clientId: json['clientId'] as String? ?? '',
    );
  }

  Comment copyWith({bool? pending}) => Comment(
    id: id,
    postSlug: postSlug,
    authorId: authorId,
    authorName: authorName,
    body: body,
    createdAt: createdAt,
    clientId: clientId,
    pending: pending ?? this.pending,
  );
}
