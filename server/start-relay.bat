@echo off
rem Hopla online relay server (needs Node.js: https://nodejs.org/)
cd /d "%~dp0"
where node >nul 2>nul || (echo Node.js is not installed. Get it from https://nodejs.org/ & pause & exit /b 1)
node relay.js
pause
