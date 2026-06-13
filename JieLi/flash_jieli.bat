@echo off
setlocal

set "SCRIPT_DIR=%~dp0"

rem Set DEFAULT_FLASH_ARGS=-NoKey here if this package should default to
rem flashing chips that have not been programmed with a key.
set "DEFAULT_FLASH_ARGS="

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%flash_jieli.ps1" %DEFAULT_FLASH_ARGS% %*
set "ERR=%ERRORLEVEL%"

echo.
if not "%ERR%"=="0" (
    echo Flash script exited with code %ERR%.
) else (
    echo Done.
)
pause
exit /b %ERR%
