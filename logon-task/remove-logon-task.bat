@echo off
rem Remove the elevated NoMoreBorder logon task. Asks for admin (UAC) if needed.
net session >nul 2>&1 || (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0logon-task.ps1" -Uninstall %*
pause
