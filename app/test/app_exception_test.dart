import 'package:blog_demo/data/app_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _dioError(
  DioExceptionType type, {
  int? statusCode,
  Object? data,
}) {
  final options = RequestOptions(path: '/api/posts');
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

  test('404 归为 notFound，不回落本地数据', () {
    final error = AppException.fromDio(
      _dioError(DioExceptionType.badResponse, statusCode: 404),
    );
    expect(error.kind, AppErrorKind.notFound);
    expect(error.canRetry, isFalse);
  });

  test('5xx 归为 server，可重试', () {
    final error = AppException.fromDio(
      _dioError(
        DioExceptionType.badResponse,
        statusCode: 503,
        data: <String, dynamic>{'error': '数据库连接失败'},
      ),
    );
    expect(error.kind, AppErrorKind.server);
    expect(error.statusCode, 503);
    expect(error.message, '数据库连接失败');
  });

  test('4xx 参数错误归为 decode 类', () {
    final error = AppException.fromStatus(400, 'pageSize 超出范围');
    expect(error.kind, AppErrorKind.decode);
    expect(error.message, 'pageSize 超出范围');
  });
}
