import 'package:dio/dio.dart';

import '../models/comment.dart';
import 'app_exception.dart';

/// 需要后端的那一小撮接口：GitHub 登录、评论。
///
/// 写操作**不做离线兜底**——假装成功是比报错更坏的体验；
/// 读评论失败就直接显示错误，让用户知道现在没有数据。
///
/// 这些接口挂在 web 站点的 `/api` 下（EdgeOne Functions 里的 Express），
/// 与 web 端共用同一套用户与评论数据。
class BlogApi {
  BlogApi({required this.dio});

  final Dio dio;

  /// 用一次性登录码换会话（App 深链回调拿到的 code）。
  Future<AuthSession> exchangeCode(String code) async {
    final data = await _post('/api/auth/token', <String, dynamic>{
      'code': code,
    });
    return _parse(() => AuthSession.fromJson(data));
  }

  /// 用已保存的 token 校验会话 / 取最新用户信息。
  Future<AuthUser> me(String token) async {
    final data = await _get('/api/auth/me', token: token);
    final user = data['user'];
    if (user is! Map<String, dynamic>) {
      throw const AppException(AppErrorKind.decode, '登录用户格式不正确');
    }
    return _parse(() => AuthUser.fromJson(user));
  }

  Future<List<Comment>> comments(String postSlug) async {
    final data = await _get(
      '/api/comments',
      query: <String, dynamic>{'post': postSlug},
    );
    final items = data['comments'];
    if (items is! List) {
      throw const AppException(AppErrorKind.decode, '评论响应格式不正确');
    }
    return _parse(
      () => items
          .whereType<Map<String, dynamic>>()
          .map(Comment.fromJson)
          .toList(growable: false),
    );
  }

  Future<Comment> addComment({
    required String postSlug,
    required String body,
    required String clientId,
    required String token,
  }) async {
    final data = await _post(
      '/api/comments',
      <String, dynamic>{
        'postSlug': postSlug,
        'body': body,
        'clientId': clientId,
      },
      token: token,
    );
    final comment = data['comment'];
    if (comment is! Map<String, dynamic>) {
      throw const AppException(AppErrorKind.decode, '评论响应格式不正确');
    }
    return _parse(() => Comment.fromJson(comment));
  }

  Future<void> deleteComment({
    required String id,
    required String token,
  }) async {
    try {
      await dio.delete<dynamic>(
        '/api/comments/${Uri.encodeComponent(id)}',
        options: _auth(token),
      );
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Options _auth(String token) =>
      Options(headers: <String, String>{'Authorization': 'Bearer $token'});

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, dynamic>? query,
    String? token,
  }) async {
    try {
      final response = await dio.get<dynamic>(
        path,
        queryParameters: query,
        options: token == null ? null : _auth(token),
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    String? token,
  }) async {
    try {
      final response = await dio.post<dynamic>(
        path,
        data: body,
        options: token == null ? null : _auth(token),
      );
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

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException catch (e) {
      throw AppException(AppErrorKind.decode, e.message);
    }
  }
}
