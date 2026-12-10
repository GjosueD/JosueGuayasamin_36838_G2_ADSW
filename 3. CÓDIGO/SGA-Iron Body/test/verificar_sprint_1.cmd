@echo off
node test/preparar_demo.mjs --reportes --anual
if errorlevel 1 exit /b %errorlevel%
node web_panel/scripts/verificar_sprint_1.mjs
