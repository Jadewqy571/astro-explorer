@echo off
python "%~dp0web\serve.py"
if errorlevel 1 pause
