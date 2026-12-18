@echo off
set JAVA_HOME=D:\JAVA\JDK\jdk-17
set GRADLE_USER_HOME=D:\FrontEnd\Program\flutter\.gradle-home
cd /d D:\FrontEnd\Program\flutter\app\android
"%JAVA_HOME%\bin\java.exe" -classpath gradle\wrapper\gradle-wrapper.jar org.gradle.wrapper.GradleWrapperMain assembleDebug --console=plain 1> D:\FrontEnd\Program\flutter\tool\gb.log 2>&1
echo EXIT=%ERRORLEVEL%
