/// 登录态与留言的模型。
library;

/// 当前登录的用户。
class AuthUser {
  const AuthUser({required this.id, required this.nickname});

  final int id;
  final String nickname;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! int) {
      throw const FormatException('用户缺少整型 id');
    }
    return AuthUser(
      id: id,
      nickname: json['nickname'] as String? ?? '匿名',
    );
  }
}

/// 登录/注册成功后后端返回的东西：一个 token + 用户信息。
class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final AuthUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final token = json['token'];
    final user = json['user'];
    if (token is! String || user is! Map<String, dynamic>) {
      throw const FormatException('登录响应格式不正确');
    }
    return AuthSession(token: token, user: AuthUser.fromJson(user));
  }
}

/// 一条留言。
class Comment {
  const Comment({
    required this.id,
    required this.nickname,
    required this.content,
    required this.createdAt,
  });

  final int id;
  final String nickname;
  final String content;
  final String createdAt;

  factory Comment.fromJson(Map<String, dynamic> json) {
    return Comment(
      id: json['id'] as int? ?? 0,
      nickname: json['nickname'] as String? ?? '匿名',
      content: json['content'] as String? ?? '',
      createdAt: json['createdAt'] as String? ?? '',
    );
  }
}
