import 'package:blog_demo/data/app_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _dioError(
  DioExceptionType type, {
  int? statusCode,
  Object? data,
}) {
  final options = RequestOptions(path: '/api/comments');
  return DioException(
    requestOptions: options,
    type: type,
    message: 'test',
    response: statusCode == null
        ? null
        : Response<Object?>(
            requestOptions: options,
            statusCode: statusCode,
            data: data,
          ),
  );
}

void main() {
  test('超时归为 timeout，且可以重试', () {
    for (final type in <DioExceptionType>[
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      final error = AppException.fromDio(_dioError(type));
      expect(error.kind, AppErrorKind.timeout);
      expect(error.canRetry, isTrue);
    }
  });

  test('连接失败归为 network', () {
    final error = AppException.fromDio(
      _dioError(DioExceptionType.connectionError),
    );
    expect(error.kind, AppErrorKind.network);
  });

  test('主动取消归为 cancelled，且不提示重试', () {
    final error = AppException.fromDio(_dioError(DioExceptionType.cancel));
    expect(error.kind, AppErrorKind.cancelled);
    expect(error.canRetry, isFalse);
  });

  test('404 归为 notFound，不提示重试', () {
    final error = AppException.fromDio(
      _dioError(
        DioExceptionType.badResponse,
        statusCode: 404,
        data: <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'NOT_FOUND',
            'message': '接口不存在。',
          },
        },
      ),
    );
    expect(error.kind, AppErrorKind.notFound);
    expect(error.canRetry, isFalse);
    expect(error.message, '接口不存在。');
  });

  test('401 归为 unauthorized，文案取后端 message', () {
    final error = AppException.fromDio(
      _dioError(
        DioExceptionType.badResponse,
        statusCode: 401,
        data: <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'UNAUTHORIZED',
            'message': '登录状态过期了，重新登录一下。',
          },
        },
      ),
    );
    expect(error.kind, AppErrorKind.unauthorized);
    expect(error.canRetry, isFalse);
    expect(error.userMessage, '登录状态过期了，重新登录一下。');
  });

  test('后端错误体 {error:{code,message}} 的 message 能被取出来', () {
    final error = AppException.fromDio(
      _dioError(
        DioExceptionType.badResponse,
        statusCode: 503,
        data: <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'UNKNOWN',
            'message': '数据库连接失败',
          },
        },
      ),
    );
    expect(error.kind, AppErrorKind.server);
    expect(error.statusCode, 503);
    expect(error.message, '数据库连接失败');
  });

  test('400 的 message 保留（例如限频/空评论）', () {
    final error = AppException.fromDio(
      _dioError(
        DioExceptionType.badResponse,
        statusCode: 429,
        data: <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'RATE_LIMITED',
            'message': '发得太快了，等 30 秒再发下一条。',
          },
        },
      ),
    );
    expect(error.kind, AppErrorKind.decode);
    expect(error.message, '发得太快了，等 30 秒再发下一条。');
    expect(error.userMessage, '发得太快了，等 30 秒再发下一条。');
  });

  test('兼容旧的字符串错误体', () {
    final error = AppException.fromDio(
      _dioError(
        DioExceptionType.badResponse,
        statusCode: 500,
        data: <String, dynamic>{'error': '旧格式报错'},
      ),
    );
    expect(error.kind, AppErrorKind.server);
    expect(error.message, '旧格式报错');
  });

  test('fromStatus 400 归为 decode 类', () {
    final error = AppException.fromStatus(400, 'pageSize 超出范围');
    expect(error.kind, AppErrorKind.decode);
    expect(error.message, 'pageSize 超出范围');
  });

  test('401 没带 message 时有默认文案', () {
    final error = AppException.fromStatus(401, null);
    expect(error.kind, AppErrorKind.unauthorized);
    expect(error.userMessage, '登录状态过期了，重新登录一下。');
  });
}
