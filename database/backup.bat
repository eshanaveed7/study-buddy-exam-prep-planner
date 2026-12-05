@echo off
REM Study Buddy - backup. Double-click to run. You will be asked for the MySQL root password.
REM If mysqldump is not found, change MYSQL_BIN to your MySQL "bin" folder.
set MYSQL_BIN=C:\Program Files\MySQL\MySQL Server 8.0\bin
set DB=study_buddy
if not exist backups mkdir backups
for /f %%i in ('powershell -NoProfile -Command "Get-Date -Format yyyy-MM-dd_HHmm"') do set TS=%%i
"%MYSQL_BIN%\mysqldump.exe" -u root -p --routines --triggers --events --single-transaction %DB% > "backups\%DB%_%TS%.sql"
if errorlevel 1 (echo Backup FAILED) else (echo Backup saved to backups\%DB%_%TS%.sql)
pause
