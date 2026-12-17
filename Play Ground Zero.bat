@echo off
rem Double-click to play Ground Zero on Windows.
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js is not installed, so opening the game directly. Get Node.js from https://nodejs.org for the full version.
  start "" "index.html"
  exit /b
)
start "" "http://localhost:8080"
node tools\serve.js 8080
