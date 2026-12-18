import 'package:blog_demo/data/cover_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('assets/ 下的相对路径放行', () {
    final source = resolveCover('assets/covers/preload-ab-test.webp');
    expect(source, isA<AssetCover>());
    expect((source as AssetCover).path, 'assets/covers/preload-ab-test.webp');
  });

  test('http / https 绝对地址放行', () {
    expect(resolveCover('https://cdn.example.com/a.png'), isA<NetworkCover>());
    expect(resolveCover('http://cdn.example.com/a.png'), isA<NetworkCover>());
  });

  test('javascript: 协议被拒绝', () {
    expect(resolveCover('javascript:alert(1)'), isA<MissingCover>());
  });

  test('file: 协议被拒绝', () {
    expect(resolveCover('file:///C:/Windows/System32/calc.exe'), isA<MissingCover>());
  });

  test('data: 协议被拒绝', () {
    expect(resolveCover('data:image/png;base64,AAAA'), isA<MissingCover>());
  });

  test('带 .. 的路径越级被拒绝', () {
    expect(resolveCover('assets/../../secret.webp'), isA<MissingCover>());
  });

  test('空串与无协议的非 assets 路径退化为缺省封面', () {
    expect(resolveCover(''), isA<MissingCover>());
    expect(resolveCover('   '), isA<MissingCover>());
    expect(resolveCover('covers/a.webp'), isA<MissingCover>());
  });

  test('host 为空的 http 地址被拒绝', () {
    expect(resolveCover('http:///a.png'), isA<MissingCover>());
  });
}
