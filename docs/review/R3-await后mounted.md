# R3 · `await` 之后直接 `setState` / 用 `context`

## AI 生成的"标准写法"

```dart
Future<void> onLike() async {
  final latest = await api.like(post.id);
  setState(() => _likeCount = latest);
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已点赞')));
}
```

## 为什么是错的

`await` 之后组件可能已经被 `pop` 掉、或者被父级移除。此时：

- `setState` 抛 `setState() called after dispose()`；
- `context` 已失效，`ScaffoldMessenger.of(context)` 抛 `Looking up a deactivated widget's ancestor`。

AI 生成异步代码时**几乎从不加这个判断**，因为它的训练样本大多是"页面永远存在"的 demo。

## 改法（`lib/ui/detail_page.dart`）

```dart
final latest = await ref.read(repositoryProvider).like(post.id);
if (!mounted) {
  return;
}
setState(() => _likeCount = latest);
```

`mounted` 判断放在**每个 await 之后、任何使用 state 或 context 之前**。

## 验证

`flutter_lints` 里的 `use_build_context_synchronously` 会在漏写时直接报 warning，
`flutter analyze` 零告警即证明没有遗漏（见 R4）。

## 面试时怎么说

"AI 写异步回调基本都不判 mounted。我的规则是：await 之后第一行就是 `if (!mounted) return;`，
然后才允许碰 state 或 context。这条现在由 lint 兜底，漏了 analyze 就红。"
