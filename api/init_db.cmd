@echo off
chcp 65001 >nul
set PYTHONIOENCODING=utf-8
cd /d "%~dp0"
echo ============================================
echo  初始化数据库 BlogDemo（会先删库再建库）
echo ============================================
.venv\Scripts\python.exe init_db.py
echo.
echo 按任意键关闭窗口...
pause >nul
