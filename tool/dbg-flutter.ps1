$env:JAVA_HOME = 'D:\JAVA\JDK\jdk-17'
$env:GRADLE_USER_HOME = 'D:\FrontEnd\Program\flutter\.gradle-home'
Set-Location 'D:\FrontEnd\Program\flutter\app'
& flutter build apk --debug -v *>&1 | Tee-Object -FilePath 'D:\FrontEnd\Program\flutter\tool\fb.log' | Select-Object -Last 40
"EXIT=$LASTEXITCODE"
