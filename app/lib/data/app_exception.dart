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
  /// 已取消的请求和 404 重试也没用。
  bool get canRetry =>
      kind != AppErrorKind.cancelled && kind != AppErrorKind.notFound;

  String get userMessage => switch (kind) {
    AppErrorKind.network => '网络不可用，已切换到离线数据',
    AppErrorKind.timeout => '请求超时，已切换到离线数据',
    AppErrorKind.server => '服务端出错（${statusCode ?? 500}），已切换到离线数据',
    AppErrorKind.notFound => '这篇文章不存在或已被删除',
    AppErrorKind.cancelled => '请求已取消',
    AppErrorKind.decode => '返回的数据格式不对',
    AppErrorKind.unknown => '出了点问题',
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
        final data = e.response?.data;
        final serverMessage = data is Map<String, dynamic>
            ? data['error'] as String?
            : null;
        return AppException.fromStatus(status, serverMessage);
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
