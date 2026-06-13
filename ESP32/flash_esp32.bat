@echo off
setlocal
set "SCRIPT_DIR=%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%flash_esp32.ps1" %*
set "ERR=%ERRORLEVEL%"
echo.
if "%ERR%"=="0" (
    echo Done.
) else (
    echo Failed with exit code %ERR%.
)
echo Press any key to close this window.
pause >nul
exit /b %ERR%
