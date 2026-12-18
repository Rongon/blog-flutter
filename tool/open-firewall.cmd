@echo off
chcp 65001 >nul
setlocal
echo 为 Flask 后端打开 5000 端口（仅当前网络，一次即可）...
powershell -NoProfile -Command "Start-Process netsh -ArgumentList 'advfirewall','firewall','add','rule','name=BlogDemo Flask 5000','dir=in','action=allow','protocol=TCP','localport=5000','profile=private' -Verb RunAs -Wait"
echo 完成。可用下面命令确认：
echo   netsh advfirewall firewall show rule name="BlogDemo Flask 5000"
pause
