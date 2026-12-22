@echo off
setlocal
cd /d "%~dp0"
if exist "%~dp0.mvn\local\wrapper\dists\apache-maven-3.9.11" set "MAVEN_USER_HOME=%~dp0.mvn\local"
call "%~dp0mvnw.cmd" %*
exit /b %ERRORLEVEL%
