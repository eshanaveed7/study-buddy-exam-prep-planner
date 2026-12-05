@echo off
REM Study Buddy - restore. Usage: restore.bat backups\study_buddy_2026-11-29_1500.sql
REM (or just double-click and type the file path when asked)
REM WARNING: this replaces the current data in the study_buddy database.
set MYSQL_BIN=C:\Program Files\MySQL\MySQL Server 8.0\bin
set DB=study_buddy
set "FILE=%~1"
if "%FILE%"=="" set /p FILE=Path of the backup file: 
"%MYSQL_BIN%\mysql.exe" -u root -p -e "CREATE DATABASE IF NOT EXISTS %DB%"
"%MYSQL_BIN%\mysql.exe" -u root -p %DB% < "%FILE%"
if errorlevel 1 (echo Restore FAILED) else (echo Restore finished)
pause
