import 'package:dio/dio.dart';

import '../models/comment.dart';
import '../models/post.dart';
import 'app_exception.dart';

/// 需要真正写数据库的那一小撮接口：登录、留言、标签。
///
/// 和文章列表不同，这里**不做离线兜底**——写操作在本地假装成功，是比报错更坏的体验；
/// 读留言失败就直接显示错误，让用户知道现在没有数据。
class SocialApi {
  SocialApi({required this.dio});

  final Dio dio;

  Future<List<TagCount>> tags() async {
    final data = await _get('/api/tags');
    final items = data['items'];
    if (items is! List) {
      throw const AppException(AppErrorKind.decode, '标签响应格式不正确');
    }
    return items
        .whereType<Map<String, dynamic>>()
        .map(TagCount.fromJson)
        .toList(growable: false);
  }

  Future<AuthSession> login({
    required String nickname,
    required String password,
  }) async {
    final data = await _post('/api/auth/login', {
      'nickname': nickname,
      'password': password,
    });
    return AuthSession.fromJson(data);
  }

  Future<AuthSession> register({
    required String nickname,
    required String password,
  }) async {
    final data = await _post('/api/auth/register', {
      'nickname': nickname,
      'password': password,
    });
    return AuthSession.fromJson(data);
  }

  Future<void> logout(String token) async {
    try {
      await dio.post<dynamic>('/api/auth/logout', options: _authOptions(token));
    } on DioException {
      // 退出失败不阻塞 UI：本地清掉 token 就等于退出，服务端那条会话会自然过期。
    }
  }

  Future<List<Comment>> comments(int postId) async {
    final data = await _get('/api/posts/$postId/comments');
    final items = data['items'];
    if (items is! List) {
      throw const AppException(AppErrorKind.decode, '留言响应格式不正确');
    }
    return items
        .whereType<Map<String, dynamic>>()
        .map(Comment.fromJson)
        .toList(growable: false);
  }

  Future<Comment> addComment({
    required int postId,
    required String content,
    required String token,
  }) async {
    final data = await _post(
      '/api/posts/$postId/comments',
      {'content': content},
      options: _authOptions(token),
    );
    return Comment.fromJson(data);
  }

  Options _authOptions(String token) =>
      Options(headers: <String, String>{'Authorization': 'Bearer $token'});

  Future<Map<String, dynamic>> _get(String path) async {
    try {
      final response = await dio.get<dynamic>(path);
      return _asMap(response.data);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    Options? options,
  }) async {
    try {
      final response = await dio.post<dynamic>(path, data: body, options: options);
      return _asMap(response.data);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw const AppException(AppErrorKind.decode, '响应不是 JSON 对象');
  }
}
