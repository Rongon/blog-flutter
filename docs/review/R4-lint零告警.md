# R4 · 让 lint 而不是人眼来守规范

## 起点

`flutter create` 的模板自带 `analysis_options.yaml`、`include: package:flutter_lints/flutter.yaml`，
但**模板代码自己就能跑出告警**，而且 AI 补全很容易带进被禁用的写法。

## 巡查到的两类问题

| 位置 | 问题 | 处理 |
| --- | --- | --- |
| `lib/data/app_exception.dart` | `switch` 没覆盖 `DioExceptionType.transformTimeout`，编译期报非穷尽 | 显式补上并归为网络类 |
| `lib/data/cover_url.dart` | 多余的 import | 删除 |

另外主动确认了两条最容易在 AI 代码里出现的规则确实是开着的：

- `avoid_print`：`lib/` 下零 `print`；
- `use_build_context_synchronously`：与 R3 配合，漏写 `mounted` 会直接报。

## 结果

```
flutter analyze  →  No issues found!  (13.9s)
```

零 error、零 warning、零 info。

## 面试时怎么说

"我不靠眼睛保证规范。项目里 `flutter analyze` 是零告警状态，
CI 里就是把这一条当门禁；AI 生成的代码要合并，先过这道。"

> 备注：最初 `flutter analyze` 报了 16 条（2 error / 4 warning / 若干 info），
> 逐条修到 0——这个过程本身就是"审查 AI 产出"的实操，而不是事后补一份文档。
