# 现代牙科面试 Demo

一个能离线跑、能讲清楚取舍的博客演示：Flutter Web 前端 + Flask + SQL Server。
内容是你自己 web 端博客的 8 篇真实文章（Markdown 自动转种子数据）+ 1 篇行业观察，
面试官可以回你的博客对照原文——不是随便找个模板改的。

## 目录

```text
flutter/
├── app/                   # Flutter 前端（dio + Riverpod）
│   ├── assets/
│   │   ├── posts.json     # 离线兜底数据（从后端导出）
│   │   ├── covers/        # 9 张栏目封面（脚本生成）
│   │   └── fonts/         # 内置中文字体（CanvasKit 不自带 CJK）
│   ├── lib/               # 业务代码：models / data / state / ui
│   └── test/              # 38 个单元 + 组件测试
├── api/                   # Flask + pyodbc + 裸 SQL
│   ├── schema.sql         # 建库建表 + 自查（纯 DDL）
│   ├── seed.sql           # 种子数据（由 tool/build_seed.py 生成，勿手改）
│   ├── app.py             # 10 个接口（文章 / 标签 / 留言 / 登录）
│   ├── db.py              # 连接与查询封装
│   ├── init_db.cmd        # 双击：初始化数据库（schema + seed）
│   └── start.cmd          # 双击：启动后端
├── tool/
│   ├── build_seed.py      # web 博客 Markdown -> api/seed.sql
│   ├── export_posts.mjs   # 后端数据 -> app/assets/posts.json
│   ├── gen_covers.py      # 生成封面图
│   └── enable-sql-tcp.cmd # 按需：打开 SQL Server 的 TCP 1433
└── docs/
    ├── 接口契约.md         # 前后端共同遵守的字段定义
    └── review/            # AI 代码审查记录 R1–R5（面试时直接翻这个）
```

> web 预览通道（`build web` + 430×932 Chrome 窗口）已于 2026-12-08 移除：
> 它与真机渲染路径并不相同，验证价值低；现在只用 **Android 模拟器 / 真机**验收。

## 跑起来

```bat
:: 1. 后端（只需第一次初始化数据库）
cd api
init_db.cmd
start.cmd

:: 2. 前端
cd ..\app
flutter run -d chrome
```

后端地址 `http://127.0.0.1:5000`，前端默认连它；连不上会自动回落到
`assets/posts.json`，界面上会标"离线数据"——面试现场断网也能演示。

要连别的地址（比如换个端口）：

```bat
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:5050
```

## 五个 Tab（与 web 端一一对应）

| Tab | 内容 / 演示点 |
| --- | --- |
| 首页 | hero 题图 + 最近 8 篇 + 做过的项目 + 风景图集（点开可缩放看大图） |
| 文章 | 搜索 300ms 防抖、分类 chips、**标签 chips（带篇数）**、共 N 篇、页码分页（`OFFSET...FETCH`）、清除全部筛选 |
| 项目 | 项目列表 + 详情页 |
| 关于 | 我在做什么 / 我平时用什么 / 经历 / 这个站是怎么做的 |
| 我的 | **真登录**（Flask + SQL Server 校验，token 存本地）、深浅色三态切换 |

详情页底部是**留言区**：未登录显示「登录之后才能留言」，登录后可发 300 字留言，
写进 `Comments` 表，刷新仍在。

底部"数据来自后端 / 本地兜底"是实时状态：后端断了会变成
"后端不可达，当前展示的是本地兜底数据"。

## 质量门禁

| 命令 | 期望 |
| --- | --- |
| `flutter analyze` | `No issues found!`（零 error / warning / info） |
| `flutter test` | 38 个测试全过 |
| `flutter build apk --release` | 构建成功，产物 `dist/blog-demo-release.apk` |

## 两个容易踩的坑（已处理）

1. **中文字体**：Flutter Web 的 CanvasKit 不自带中文字形，离线环境也拿不到
   Google Fonts 的 Noto 回退，中文会变成方框。这里把系统宋体打进
   `assets/fonts/STSong.ttf` 并在 `ThemeData` 里设成主字体
   （只挂 `fontFamilyFallback` 会让芯片这类组件用 Roboto 的度量算宽度、却用宋体画字形，
   文字被截成一个字，所以必须同时设 `fontFamily`）。

   > 版权提示：`STSong.ttf` 取自本机 Windows 字体，**仅用于本地演示**。
   > 真要发布，换成 OFL 授权的思源宋体 / Noto Serif SC。

2. **服务端进程**：后端是独立进程，不要用会吞掉输出管道的包装命令启动，
   否则父进程不退出，看起来"任务卡住"，杀任务时会把整个进程树一起带走。

## 状态

- [x] 数据库设计与种子数据（8 表 / 9 篇 / 3 分类 / 15 标签）
- [x] 10 个接口 + 错误处理 + 参数化 SQL（已用 curl 逐项验证）
- [x] 离线兜底数据导出
- [x] 封面图生成
- [x] Flutter 前端五 Tab + 登录留言（`flutter analyze` 零告警）
- [x] 单元测试与 `docs/review/` 审查记录（R1–R5）
- [x] Android release APK（`dist/blog-demo-release.apk`，55 MB，debug 证书签名，可直接安装）

## 在电脑上看

**当前交付方式（2026-12-09 与用户确认，默认走这条）**：Flutter Web + 手机尺寸预览窗。

```bash
# 后端（SQL 认证，Windows 认证在 agent 会话里会 SSPI 失败）
SQL_USER=sa SQL_PASSWORD=*** python api/app.py      # :5000

# 前端
cd app && flutter build web --release               # 约 100–120 秒
python -m http.server 8081 -d build/web             # :8081

# 预览窗：Chrome app 模式 + 430×932 视口
chrome --app=http://127.0.0.1:8081/ --window-size=430,940 \
       --remote-debugging-port=9336 --user-data-dir=<workspace>/.toolchain/cdp-preview
# 再用 CDP 设视口：Emulation.setDeviceMetricsOverride {width:430,height:932,dpr:1,mobile:false}
```

改动流程：改 `lib/` → `flutter build web --release` → `Page.reload` → 用户看窗口。
**一轮约 2 分钟，用户已确认接受这个速度**；不追求热重载，Gradle 那条线先停着。

**只看渲染效果（真机口径）**：`flutter run -d emulator-5554`——当前被 Gradle 客户端静默退出卡住，未跑通。
**要一个能装的包**：`bash tool/build-apk.sh`，产物在 `dist/`（同样受 Gradle 问题影响）。

模拟器首次准备（一次性）：

```powershell
# 1. Android Studio → SDK Manager → SDK Tools，勾 Android SDK Command-line Tools (latest)
# 2. 接受许可
flutter doctor --android-licenses
# 3. 建 AVD（已在 Android Studio Device Manager 里建过就跳过）
avdmanager create avd -n pixel7 -k "system-images;android-36;google_apis;x86_64"
# 4. 启动
emulator -avd pixel7
```

> 本机 `ANDROID_AVD_HOME` 指到 `D:\AndroidVirtualDevice`，AVD 不会写 C 盘。

## 为什么没有 web / 桌面版

`flutter build web` 与手机端**渲染路径不完全一致**（CanvasKit vs Impeller），拿它验收等于
自欺；`flutter build windows` 需要 MSVC C++ 工具链（2–4 GB），为一个演示工程不值得。

**唯一验收口径：Android 模拟器或真机。**

## 手机连电脑的后端（必读）

手机上的 `127.0.0.1` 指**手机自己**，不是你的电脑。所以手机装好 App 后，默认会走
"离线数据"——**功能都在，但登录和留言用不了**。要连上电脑的后端，三步：

1. **电脑上查 IP**：`ipconfig` → WLAN 的 IPv4，比如 `192.168.3.11`；
2. **手机和电脑连同一个 Wi-Fi**；
3. **App 里改地址**：「我的 → 服务端地址」填 `http://192.168.3.11:5000`，保存即可
   （会记住，换个 Wi-Fi 再改一次就行，不用重新打包）。

电脑这边要满足两个条件：

- 后端监听所有网卡：`app.run(host="0.0.0.0")`（已改好），`api/start.cmd` 启动即可；
- 防火墙放行 5000：双击 `tool/open-firewall.cmd`（弹 UAC 点"是"），只需一次。

也可以在打包时写死：

```bash
bash tool/build-apk.sh --dart-define=API_BASE_URL=http://192.168.3.11:5000
```

> 面试现场如果对方没有 Wi-Fi，就用手机热点连电脑，IP 会变成 `172.20.10.x`，
> 在 App 里改一次地址即可——这也是留那个输入框的原因。

## 装到手机上

```
dist/blog-demo-release.apk   ← 拷到手机，点开安装（会提示"未知来源"，允许即可）
```

安装后桌面上叫「技术博客」，图标是 Flutter 默认图标。

**打开就是完整的**：9 篇文章全文 + 9 张封面 + 中文宋体都打包在 APK 里，
手机连不上你电脑的后端时会自动走离线数据，顶部显示一行
「后端不可达，当前展示的是本地兜底数据」。这是设计，不是报错。

想在手机上演示**真后端**（跳过分页、点赞写库）：

1. 电脑和后端开着，手机和电脑连同一个 WiFi；
2. 查电脑内网 IP：`ipconfig` 找 IPv4 地址，比如 `192.168.1.23`；
3. 重新打一个包：
   ```
   flutter build apk --release --dart-define=API_BASE_URL=http://192.168.1.23:5000
   ```
4. Windows 防火墙要放行 5000 端口，Flask 也要监听 `0.0.0.0`（当前默认只绑 `127.0.0.1`）。

> 面试现场建议用**离线包**：不依赖任何网络，也不会因为公司 WiFi 隔离而翻车。

### 打包时的三个环境坑（换机器要重踩）

1. `java.exe` 在这台机器上**只能写工作区内的路径**——`C:\Users\...\.gradle`、
   `C:\Users\...\AppData\Local\Temp`、`D:\AndroidSDK` 都会被拒绝访问。
   所以全部重定向到工作区：`GRADLE_USER_HOME`、`ANDROID_HOME`、`ANDROID_USER_HOME`
   （指向 `...\.android` 那一层）、`TMP`/`TEMP`/`APPDATA`/`HOME`。
2. Gradle 9.5 默认开配置缓存，在这个版本会抛
   `IllegalStateException: The settings are not yet available for build`，
   已在 `android/gradle.properties` 里关掉，并让 Kotlin 编译器跑在 daemon 进程内
   （`kotlin.compiler.execution.strategy=in-process`），避免它去写系统临时目录。
3. 这个 demo 没有原生代码，`ndkVersion` 那行已注释掉；真要加原生插件再装 NDK 并恢复。
