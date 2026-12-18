$env:JAVA_HOME = 'D:\JAVA\JDK\jdk-17'
$env:GRADLE_USER_HOME = 'D:\FrontEnd\Program\flutter\.gradle-home'
$env:TEMP = 'D:\FrontEnd\Program\flutter\.toolchain\tmp'
$env:TMP = 'D:\FrontEnd\Program\flutter\.toolchain\tmp'
Set-Location 'D:\FrontEnd\Program\flutter\app\android'
& "$env:JAVA_HOME\bin\java.exe" -classpath "gradle\wrapper\gradle-wrapper.jar" org.gradle.wrapper.GradleWrapperMain assembleDebug --console=plain 1> 'D:\FrontEnd\Program\flutter\tool\gp.out' 2> 'D:\FrontEnd\Program\flutter\tool\gp.err'
"EXIT=$LASTEXITCODE"
