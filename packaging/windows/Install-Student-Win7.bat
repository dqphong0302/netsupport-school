@echo off
setlocal enabledelayedexpansion
REM Classroom Student Installer for Windows 7 SP1 x64 (also compatible with Win 8/10/11)
REM Usage: Install-Student-Win7.bat [ROOM_NAME] [TEACHER_IP]

net session >nul 2>&1
if %errorlevel% neq 0 (
  echo [ERROR] Please right-click and "Run as administrator".
  pause
  exit /b 1
)

set "ROOM=%~1"
set "TEACHER_IP=%~2"
set "SRC=%~dp0"
set "DST=%ProgramFiles%\Classroom Student"

echo === Checking Windows 7 prerequisites ===
if not exist "%SystemRoot%\System32\ucrtbase.dll" (
  echo [WARNING] Universal CRT (KB2999226) is not detected in System32.
  echo           If ClassroomStudent.exe fails to start on Windows 7, install:
  echo           Windows6.1-KB2999226-x64.msu (or Visual C++ 2015-2022 Redistributable x64).
)

echo === Stopping previous Classroom Student / GuardService ===
sc stop ClassroomGuardService >nul 2>&1
taskkill /F /IM ClassroomStudent.exe >nul 2>&1
taskkill /F /IM ClassroomGuardService.exe >nul 2>&1

echo === Copying binaries to "%DST%" ===
if not exist "%DST%" mkdir "%DST%"
copy /Y "%SRC%ClassroomStudent.exe" "%DST%\" >nul
if exist "%SRC%ClassroomGuardService.exe" copy /Y "%SRC%ClassroomGuardService.exe" "%DST%\" >nul
if exist "%SRC%d3dcompiler_47.dll" copy /Y "%SRC%d3dcompiler_47.dll" "%DST%\" >nul

REM Copy Win7 shim DLLs ONLY on Windows 7 (version 6.1.*) so Win10/11 system combase.dll is never shadowed.
ver | findstr /C:"Version 6.1" >nul
if %errorlevel% equ 0 (
  echo === Detected Windows 7: installing Win7 compatibility shims ===
  if exist "%SRC%win7-shims\*.dll" copy /Y "%SRC%win7-shims\*.dll" "%DST%\" >nul
)

echo === Writing Room / Teacher configuration ===
reg add "HKLM\SOFTWARE\Classroom\Student" /v InstallDir /t REG_SZ /d "%DST%" /f >nul
if not "%ROOM%"=="" reg add "HKLM\SOFTWARE\Classroom\Student" /v RoomName /t REG_SZ /d "%ROOM%" /f >nul
if not "%TEACHER_IP%"=="" reg add "HKLM\SOFTWARE\Classroom\Student" /v TeacherIp /t REG_SZ /d "%TEACHER_IP%" /f >nul

echo === Opening Windows Firewall ===
netsh advfirewall firewall delete rule name="Classroom Student" >nul 2>&1
netsh advfirewall firewall add rule name="Classroom Student" dir=in action=allow program="%DST%\ClassroomStudent.exe" enable=yes profile=domain,private >nul

echo === Registering auto-start on user login ===
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" /v ClassroomStudent /t REG_SZ /d "\"%DST%\ClassroomStudent.exe\" --role student" /f >nul

if exist "%DST%\ClassroomGuardService.exe" (
  echo === Registering ClassroomGuardService ===
  sc delete ClassroomGuardService >nul 2>&1
  sc create ClassroomGuardService binPath= "\"%DST%\ClassroomGuardService.exe\" --role guard-service" start= auto DisplayName= "Classroom Guard Service" >nul
  sc start ClassroomGuardService >nul 2>&1
)

echo === Starting Classroom Student ===
start "" "%DST%\ClassroomStudent.exe" --role student

echo.
echo [OK] Classroom Student installed to "%DST%".
if not "%ROOM%"=="" echo      Room: %ROOM%
if not "%TEACHER_IP%"=="" echo      Teacher IP: %TEACHER_IP%
endlocal
exit /b 0
