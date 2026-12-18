@echo off
rem Copyright (c) 2026 ishesensei. Personal use only. See https://github.com/ishesensei/llr-bridge/blob/main/LICENSE
rem Double-click me to start LLR Control.
if not exist "%~dp0engine\LLR_Control.ps1" (
  echo.
  echo   Please EXTRACT this zip file first!
  echo   Right-click the zip file -^> "Extract All..." -^> then run "LLR Control.bat" from the extracted folder.
  echo.
  pause
  exit /b 1
)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0engine\LLR_Control.ps1"
