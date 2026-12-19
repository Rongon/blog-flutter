# 博客 Android App（Flutter）

同一个后端的第二个前端：文章来自 `Program2026/content/posts` 同一份 Markdown，
登录/评论走 `https://www.nognor.com/api`（EdgeOne Functions + Supabase 托管的 PostgreSQL，经 postgrest-js 走 Data API）。
旧 Flask + SQL Server 版本保留在 `_legacy_flask/`（不编译、不删）。

## 目录

```text
flutter/
├── app/                   # Flutter 客户端（dio + Riverpod）
│   ├── assets/
│   │   ├── posts.json     # 9 篇文章（tool/build_posts.py 从 web 仓库生成）
│   │   ├── img/ covers/   # 封面与风景图
│   │   └── fonts/         # STSong.ttf（CanvasKit 不自带 CJK）
│   ├── lib/               # models / data / state / ui
│   └── test/              # 64 个单元 + 组件测试
├── tool/
│   ├── build_posts.py     # web 博客 Markdown -> app/assets/posts.json（带 slug）
│   ├── build-apk.ps1      # 一键打 release APK（本机 PowerShell）
│   └── build-apk.sh       # 同上，Git Bash/WSL 版
├── _legacy_flask/         # 旧 Flask 后端与旧 Dart 代码（归档）
├── api/                   # 旧 Flask 后端（归档保留）
└── docs/                  # 接口契约、审查记录、演示脚本
```

## 跑起来

```powershell
cd app
flutter analyze                 # 期望：No issues found!
flutter test                    # 期望：64 个测试全过
flutter build web --no-tree-shake-icons   # 本地预览用（不部署）
powershell -File ..\tool\build-apk.ps1    # 产物：dist\rongon-blog-release.apk
```

本地预览（Flutter Web，仅看渲染；不含登录）：

```powershell
python -m http.server 8788 --bind 127.0.0.1 -d build/web
# 打开 http://127.0.0.1:8788/
```

## 五个 Tab

| Tab | 内容 |
| --- | --- |
| 首页 | 最近 8 篇 + 项目 + 风景图集 |
| 文章 | 搜索 300ms 防抖、分类/标签 chips、页码分页、清除筛选（全部本地） |
| 项目 | 项目列表 + 详情 |
| 关于 | 我在做什么 / 技术栈 / 经历 |
| 我的 | GitHub 登录、退出、深浅色三态 |

详情页评论：未登录「评论需要先登录。」+「用 GitHub 登录」；登录后可发 1000 字评论，
自己的评论可删除（确认后），发送带 `clientId` 幂等键，失败回滚并恢复草稿。

## 登录（GitHub OAuth + 深链）

1. 点「用 GitHub 登录」→ 系统浏览器打开
   `https://www.nognor.com/api/auth/github/login?redirect_uri=nognorapp://auth`
2. 后端 302 回 `nognorapp://auth?code=<64hex>`，App 深链接到该 code
3. App `POST /api/auth/token {code}` → `{token, user}`，存 flutter_secure_storage
4. 之后评论带 `Authorization: Bearer <token>`（7 天有效）

API 默认 `https://www.nognor.com`，可用 `--dart-define=API_BASE_URL=...` 覆盖。
评论接口：`GET /api/comments?post=<slug>`、`POST /api/comments`、`DELETE /api/comments/:id`，
详见 `docs/接口契约.md` 与 web 仓库 `cloud-functions/api/[[default]].js`。

## 打包环境（本机）

- Flutter：`D:\Flutter\bin\flutter.bat`（3.50.1 / Dart 3.14.0）
- JDK：`D:\JAVA\JDK\jdk-17`
- Android SDK：`D:\AndroidVirtualDevice`（含 NDK 28.2.13676358、Platform 36）
- `PUB_CACHE`/`TMP`/`GRADLE_USER_HOME` 指到 `flutter\.toolchain` 与 `.gradle-home`（不写 C 盘）
- 包名 `com.rongon.blog`，应用名 `Rongon's Blog`，minSdk 24（由插件决定）
- `dist/rongon-blog-release.apk` 为 release 包（debug 证书签名，可直接安装）

### 踩过的坑

1. **中文字体**：Flutter Web 的 CanvasKit 不自带中文字形，需把 `STSong.ttf` 打进 assets
   并设 `fontFamily`（只设 fallback 会让芯片宽度按 Roboto 度量算）。`STSong.ttf` 取自本机
   Windows 字体，**仅本地演示**；发布请换 OFL 的思源宋体/Noto Serif SC。
2. **NDK**：Flutter 3.50 的 `forceNdkDownload` 会强制装 NDK 28.2.13676358；本机新版
   `sdkmanager.bat` 委托给 Android CLI，`ndk;版本` 语法已失效，需手动执行
   `android sdk --sdk=D:\AndroidVirtualDevice install ndk/28.2.13676358`。
3. `path_provider_android` 2.3.2 依赖 `jni`（需要 NDK 原生编译），在
   `pubspec.yaml` 的 `dependency_overrides` 降到 2.2.23（纯 Kotlin 实现）。

## 状态

- [x] 主题（报纸风）、五 Tab、本地文章数据（9 篇）
- [x] GitHub OAuth 深链登录（Android）
- [x] 评论（按 slug 归属、1000 字、幂等 clientId、删除自己的、乐观更新）
- [x] flutter analyze 零告警、64 测试全过
- [x] Flutter Web 本地预览构建
- [x] release APK（59.3 MB，`dist/rongon-blog-release.apk`）
- [ ] 真机验证登录/评论（需人工装到手机上点一遍）
