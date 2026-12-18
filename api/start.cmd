@echo off
chcp 65001 >nul
set PYTHONIOENCODING=utf-8
cd /d "%~dp0"
echo ============================================
echo  启动 Flask 后端
echo  这个窗口不要关，关掉就等于停止服务
echo ============================================
.venv\Scripts\python.exe -c "import socket;s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);s.connect(('8.8.8.8',80));ip=s.getsockname()[0];print();print('  局域网地址（手机里要填这个）: http://'+ip+':5000');print('  手机自检：用手机浏览器打开 http://'+ip+':5000/api/health')"
echo.
echo.
.venv\Scripts\python.exe app.py
echo.
echo 服务已停止。
pause >nul
