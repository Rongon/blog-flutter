# 一键打 Android release APK（本机 PowerShell 5.1 版本）。
#
# 环境变量的作用：
# - PUB_CACHE / TMP / TEMP / HOME / APPDATA：指到工作区 .toolchain，不写 C 盘；
# - GRADLE_USER_HOME：Gradle 缓存放工作区；
# - JAVA_HOME / ANDROID_HOME：本机真实安装位置（不是 .toolchain 里的副本）。

$root = 'D:\FrontEnd\Program\flutter'
$toolchain = Join-Path $root '.toolchain'

$env:PUB_CACHE = Join-Path $toolchain 'pub-cache'
$env:TMP = Join-Path $toolchain 'tmp'
$env:TEMP = $env:TMP
$env:HOME = Join-Path $toolchain 'home'
$env:APPDATA = Join-Path $toolchain 'appdata'
$env:GRADLE_USER_HOME = Join-Path $root '.gradle-home'
$env:JAVA_HOME = 'D:\JAVA\JDK\jdk-17'
$env:ANDROID_HOME = 'D:\AndroidVirtualDevice'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'

Set-Location (Join-Path $root 'app')
& 'D:\Flutter\bin\flutter.bat' build apk --release @args

if ($LASTEXITCODE -eq 0) {
    $dist = Join-Path $root 'dist'
    New-Item -ItemType Directory -Force -Path $dist | Out-Null
    $apk = Join-Path $dist 'rongon-blog-release.apk'
    Copy-Item 'build\app\outputs\flutter-apk\app-release.apk' $apk -Force
    Get-Item $apk | Select-Object FullName, Length
}
