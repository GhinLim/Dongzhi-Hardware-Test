@echo off
setlocal enabledelayedexpansion

set "ROOT_DIR=%~dp0"
set "DEMO_DIR=%ROOT_DIR%project\offline_asr_llm_aiot_uart_sample"
set "FIRMWARE_DIR=%DEMO_DIR%\firmware"
set "MAKEFILE=%DEMO_DIR%\project_file\makefile"
set "SDK_PATH=%ROOT_DIR%."

for /f "usebackq tokens=1-3" %%i in ("%MAKEFILE%") do (
	if "%%i" equ "SDK_PATH" (
		set "SDK_PATH=%%k"
	)
)

set "SDK_PATH=!SDK_PATH:/=\!"

if not exist "!SDK_PATH!\tools\PACK_UPDATE_TOOL.exe" (
	set "SDK_PATH=%ROOT_DIR%."
)

set "TOOLS_PATH=!SDK_PATH!\tools"

if not exist "!TOOLS_PATH!\PACK_UPDATE_TOOL.exe" (
	echo PACK_UPDATE_TOOL.exe not found:
	echo !TOOLS_PATH!\PACK_UPDATE_TOOL.exe
	pause
	exit /b 1
)

pushd "%FIRMWARE_DIR%"
start "" /D "%FIRMWARE_DIR%" "!TOOLS_PATH!\PACK_UPDATE_TOOL.exe"
popd

@echo on
