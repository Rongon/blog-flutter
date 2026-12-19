import 'package:dio/dio.dart';

/// 错误分类。
///
/// UI 不应该看到 DioException / SocketException 这些实现细节，
/// 只应该看到「能不能重试」和「给用户看什么话」。
enum AppErrorKind {
  network,
  timeout,
  server,
  notFound,
  unauthorized,
  cancelled,
  decode,
  unknown,
}

class AppException implements Exception {
  const AppException(this.kind, this.message, {this.statusCode});

  final AppErrorKind kind;
  final String message;
  final int? statusCode;

  /// 只有可重试的错误才给用户「重试」按钮；
  /// 已取消、404、401 重试也没用。
  bool get canRetry =>
      kind != AppErrorKind.cancelled &&
      kind != AppErrorKind.notFound &&
      kind != AppErrorKind.unauthorized;

  /// 给用户看的话：后端已经返回了中文 message 时优先用它。
  String get userMessage => switch (kind) {
    AppErrorKind.network => '网络不可用，稍后再试',
    AppErrorKind.timeout => '请求超时，稍后再试',
    AppErrorKind.server => '服务端出错（${statusCode ?? 500}），稍后再试',
    AppErrorKind.notFound => '内容不存在或已被删除',
    AppErrorKind.unauthorized =>
      message.isEmpty ? '登录状态过期了，重新登录一下。' : message,
    AppErrorKind.cancelled => '请求已取消',
    AppErrorKind.decode => message.isEmpty ? '返回的数据格式不对' : message,
    AppErrorKind.unknown => message.isEmpty ? '出了点问题' : message,
  };

  factory AppException.fromDio(DioException e) {
    switch (e.type) {
      case DioExceptionType.cancel:
        return const AppException(AppErrorKind.cancelled, '请求已取消');
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return AppException(AppErrorKind.timeout, '请求超时：${e.message ?? ''}');
      case DioExceptionType.connectionError:
      case DioExceptionType.transformTimeout:
        return AppException(AppErrorKind.network, '连接失败：${e.message ?? ''}');
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode ?? 0;
        return AppException.fromStatus(status, _serverMessage(e.response?.data));
      case DioExceptionType.badCertificate:
        return const AppException(AppErrorKind.network, '证书校验失败');
      case DioExceptionType.unknown:
        return AppException(AppErrorKind.unknown, e.message ?? '未知网络错误');
    }
  }

  factory AppException.fromStatus(int status, String? serverMessage) {
    if (status == 404) {
      return AppException(
        AppErrorKind.notFound,
        serverMessage ?? '资源不存在',
        statusCode: status,
      );
    }
    if (status == 401) {
      return AppException(
        AppErrorKind.unauthorized,
        serverMessage ?? '登录状态过期了，重新登录一下。',
        statusCode: status,
      );
    }
    if (status >= 500) {
      return AppException(
        AppErrorKind.server,
        serverMessage ?? '服务端错误',
        statusCode: status,
      );
    }
    if (status >= 400) {
      return AppException(
        AppErrorKind.decode,
        serverMessage ?? '请求参数有误',
        statusCode: status,
      );
    }
    return AppException(
      AppErrorKind.unknown,
      serverMessage ?? '未知状态码',
      statusCode: status,
    );
  }

  @override
  String toString() => 'AppException($kind, $message)';
}

/// 后端错误体是 `{ "error": { "code": "...", "message": "..." } }`；
/// 万一某层包装成了别的东西，也尽力把 message 找出来。
String? _serverMessage(dynamic data) {
  if (data is! Map) {
    return null;
  }
  final error = data['error'];
  if (error is Map) {
    final message = error['message'];
    if (message is String && message.isNotEmpty) {
      return message;
    }
    return null;
  }
  if (error is String && error.isNotEmpty) {
    return error;
  }
  return null;
}
