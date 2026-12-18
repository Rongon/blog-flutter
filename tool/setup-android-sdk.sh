#!/usr/bin/env bash
# 手动铺 Android SDK 组件：sdkmanager 在本机取不到仓库清单（Java 侧网络问题），
# 改成直接下载官方 zip 并按目录约定摆放，效果等价。
set -euo pipefail

SDK=/d/AndroidSDK
BASE=https://dl.google.com/android/repository
TMP=$SDK/.dl
mkdir -p "$TMP" "$SDK/platforms" "$SDK/build-tools"

get() { # $1=url $2=outfile
  if [ ! -s "$2" ]; then
    echo "downloading $(basename "$2")"
    curl -L --retry 3 --max-time 1800 -o "$2" "$1"
  fi
  ls -l "$2" | awk '{print "  ", $5, $9}'
}

place() { # $1=zip $2=dest
  local work="$TMP/x"
  rm -rf "$work"; mkdir -p "$work"
  python -c "import zipfile,sys;zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$1" "$work"
  local inner
  inner=$(find "$work" -maxdepth 1 -mindepth 1 -type d | head -1)
  rm -rf "$2"
  mv "$inner" "$2"
  echo "placed -> $2"
}

get "$BASE/platform-tools_r37.0.3-win.zip" "$TMP/platform-tools.zip"
place "$TMP/platform-tools.zip" "$SDK/platform-tools"

get "$BASE/platform-36_r02.zip" "$TMP/platform-36.zip"
place "$TMP/platform-36.zip" "$SDK/platforms/android-36"

get "$BASE/build-tools_r36_windows.zip" "$TMP/build-tools-36.zip"
place "$TMP/build-tools-36.zip" "$SDK/build-tools/36.0.0"

get "$BASE/build-tools_r35_windows.zip" "$TMP/build-tools-35.zip"
place "$TMP/build-tools-35.zip" "$SDK/build-tools/35.0.0"

rm -rf "$TMP"
echo "OK"
ls "$SDK"
