@echo off
title Actualizar mi PC
net session >nul 2>&1
if errorlevel 1 (
  echo Responda SI en la ventana que aparece.
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Actualizar-PC.ps1" -SoloRevisar
