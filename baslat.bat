@echo off
chcp 65001 >nul
title Su ve Kanalizasyon Yonetimi - Web Paneli

echo ============================================================
echo   Su ve Kanalizasyon Yonetimi (SQL Server + FastAPI)
echo ============================================================
echo.

where python >nul 2>&1
if errorlevel 1 (
    echo [HATA] Python bulunamadi. Lutfen Python 3.10+ kurun.
    pause
    exit /b 1
)

echo [1/2] Gerekli Python paketleri kontrol ediliyor...
python -m pip install -q -r "%~dp0web\requirements.txt"

echo [2/2] Sunucu baslatiliyor: http://127.0.0.1:8000
echo       Swagger API:          http://127.0.0.1:8000/docs
echo.
start "" http://127.0.0.1:8000
python "%~dp0web\app.py"
pause
