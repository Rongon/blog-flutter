@echo off
set JAVA_HOME=D:\JAVA\JDK\jdk-17
set GRADLE_USER_HOME=D:\FrontEnd\Program\flutter\.gradle-home
cd /d D:\FrontEnd\Program\flutter\app\android
call gradlew.bat assembleDebug --console=plain > D:\FrontEnd\Program\flutter\tool\gb.log 2>&1
echo EXIT=%ERRORLEVEL%
