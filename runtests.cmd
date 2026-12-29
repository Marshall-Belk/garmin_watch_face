@echo off
rem Runs a test level from tests\levels.conf, for example: runtests quick
rem Not called "test": that is a built-in command in Git Bash, which would report success
rem without running anything.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\runtests.ps1" %*
exit /b %ERRORLEVEL%
