#!/usr/bin/env bash
# 开发用：一次性起模拟器 + flutter run（debug），之后改代码按 r 热重载，1–2 秒见效。
#
#   bash tool/dev.sh            # 没有模拟器就起，然后进 debug 会话
#   bash tool/dev.sh --no-run   # 只把模拟器起起来
#
# 为什么不用 flutter build apk：那是给"交付"用的，3–5 分钟。
# 日常验证只要看到画面，热重载就够了。

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

# ---- 环境钉死，不依赖系统 JAVA_HOME（本机 JAVA_HOME 指向无效的 D:\JAVA）----
export JAVA_HOME="$ROOT/.toolchain/jdk-17.0.21.1+2"
export GRADLE_USER_HOME="$ROOT/.toolchain/gradle-home"
export ANDROID_SDK_ROOT="D:/AndroidVirtualDevice"
export ANDROID_HOME="$ANDROID_SDK_ROOT"
export ANDROID_AVD_HOME="$ANDROID_SDK_ROOT/avd"
export ANDROID_USER_HOME="$ROOT/.toolchain/android-home"
export PATH="$JAVA_HOME/bin:$ANDROID_SDK_ROOT/platform-tools:$ANDROID_SDK_ROOT/emulator:$PATH"

AVD="${AVD_NAME:-blogdemo}"
FLUTTER="${FLUTTER_BIN:-/d/Flutter/bin/flutter}"

# 依赖缓存是"重建代价"，不是垃圾：删掉要重下 229 MB + 重编插件（10 分钟）。
[ -d "$GRADLE_USER_HOME" ] || { echo "!! 缺少 $GRADLE_USER_HOME（Gradle 构建缓存），构建会从头再来"; }

# ---- 模拟器：没在跑就起 ----
if ! adb devices | grep -q emulator; then
  echo "== 启动模拟器 $AVD（首次约 60–90 秒）"
  nohup "$ANDROID_SDK_ROOT/emulator/emulator.exe" -avd "$AVD" \
    -no-window -no-audio -no-boot-anim -no-snapshot \
    -gpu swiftshader_indirect -memory 2048 \
    >"$ROOT/.toolchain/emulator.log" 2>&1 &
  adb wait-for-device
  echo -n "== 等待系统启动完成"
  for _ in $(seq 1 120); do
    if [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; then echo " ok"; break; fi
    echo -n "."; sleep 2
  done
fi

DEVICE="$(adb devices | awk '/emulator/{print $1; exit}')"
echo "== 设备：$DEVICE"

if [ "${1:-}" = "--no-run" ]; then
  echo "== 模拟器已就绪。要用界面看，执行：bash tool/dev.sh"
  exit 0
fi

# ---- 后端（登录/留言要它）；没起就起 ----
if ! curl -s -m 2 http://127.0.0.1:5000/api/health >/dev/null 2>&1; then
  echo "== 启动 Flask 后端"
  (cd "$ROOT/api" && nohup .venv/Scripts/python.exe app.py >"$ROOT/.toolchain/api.log" 2>&1 &)
  sleep 3
fi

# 模拟器里 127.0.0.1:5000 指向自己，用 reverse 转发到宿主机
adb reverse tcp:5000 tcp:5000 >/dev/null 2>&1 || true

echo "== 进入 flutter run（debug）。改完代码按 r 热重载、R 热重启、q 退出"
echo "   注意：这里要占一个终端窗口，别关"
cd "$ROOT/app"
exec "$FLUTTER" run -d "$DEVICE" --dart-define=API_BASE_URL=http://127.0.0.1:5000
