#!/usr/bin/env bash
# 一键打 Android release APK。
#
# 为什么需要这么长的环境变量：这台机器上的 java.exe / dart.exe 只能写工作区内的路径，
# C:\Users\...\.gradle、%TEMP%、C:\Users\...\.android 一律"拒绝访问"。
# 所以把 Gradle 家目录、SDK、临时目录、APPDATA 全部指到工作区里。
#
# 注意：给 Flutter/JVM 的路径必须是 Windows 写法（D:\...），
# 写成 MSYS 写法（/d/...）Dart 认不出来，会报 "failed to create a directory"。
#
# 用法：bash tool/build-apk.sh [额外的 flutter build 参数]
set -euo pipefail

ROOT_POSIX=/d/FrontEnd/Program/flutter
ROOT_WIN='D:\FrontEnd\Program\flutter'
TOOLCHAIN_WIN="$ROOT_WIN\\.toolchain"

export HOME="$TOOLCHAIN_WIN\\home"
export APPDATA="$TOOLCHAIN_WIN\\appdata"
# Pub 缓存也放工作区：默认的 C:\Users\...\AppData\Local\Pub\Cache 现在写不进去
# （"创建临时目录失败 (OS Error: 拒绝访问)"），放 D 盘也顺便省 C 盘空间。
export PUB_CACHE="$TOOLCHAIN_WIN\\pub-cache"
export TMP="$TOOLCHAIN_WIN\\tmp"
export TEMP="$TMP"
export TMPDIR="$TMP"
export GRADLE_USER_HOME="$ROOT_WIN\\.gradle-home"
export JAVA_HOME="$TOOLCHAIN_WIN\\jdk-17.0.21.1+2"
export ANDROID_HOME="$TOOLCHAIN_WIN\\android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_USER_HOME="$TOOLCHAIN_WIN\\android-user\\.android"
export CI=true
export FLUTTER_SUPPRESS_ANALYTICS=true

mkdir -p "$HOME" "$APPDATA" "$TMP" "$ANDROID_USER_HOME"

# 用用户自己装的 Flutter（D:\Flutter）。以前这里指向 .toolchain 里的副本，
# 是为了绕过"只能写工作区"的沙箱限制；现在构建有 full-access，不需要副本了。
FLUTTER="/d/Flutter/bin/flutter"

cd "$ROOT_POSIX/app"
"$FLUTTER" build apk --release "$@"

mkdir -p "$ROOT_POSIX/dist"
cp "build/app/outputs/flutter-apk/app-release.apk" "$ROOT_POSIX/dist/blog-demo-release.apk"
ls -lh "$ROOT_POSIX/dist/blog-demo-release.apk"
