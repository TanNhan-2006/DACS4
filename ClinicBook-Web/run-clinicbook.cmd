@echo off
setlocal
cd /d "%~dp0"
set "CLINICBOOK_JAVA=java.exe"
if defined JAVA_HOME if exist "%JAVA_HOME%\bin\java.exe" set "CLINICBOOK_JAVA=%JAVA_HOME%\bin\java.exe"
if exist "%~dp0runtime\bin\java.exe" set "CLINICBOOK_JAVA=%~dp0runtime\bin\java.exe"
"%CLINICBOOK_JAVA%" -jar "%~dp0ClinicBook-Web.jar" %*
exit /b %ERRORLEVEL%
