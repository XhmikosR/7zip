@echo off
rem Usage: build.bat [7za|compile]
rem 7za     = compile only 7za.exe, without the packages
rem compile = compile everything, without the packages
setlocal

cd /d "%~dp0" || exit /b 1
set "RET=1"

if not "%~1"=="" if /i not "%~1"=="7za" if /i not "%~1"=="compile" echo Usage: build.bat [7za^|compile] & exit /b 1

call :SubVSPath
if not exist "%VS_PATH%" echo ERROR: Visual Studio NOT FOUND! & goto end

call :SubBuild amd64 x64 CPP\7zip\Bundles\Alone || goto end
if /i "%~1"=="7za" set "RET=0" & goto end

for %%D in (Bundles\Format7zF Bundles\SFXCon Bundles\SFXWin UI\Console UI\Explorer UI\FileManager UI\GUI) do (
  call :SubBuild amd64 x64 CPP\7zip\%%D || goto end
)
call :SubBuild amd64 x64 C\Util\7zipInstall || goto end
call :SubBuild amd64 x64 C\Util\7zipUninstall || goto end
rem the x64 installer also needs the 32-bit shell extension
call :SubBuild x86 x86 CPP\7zip\UI\Explorer || goto end

if /i not "%~1"=="compile" call "%~dp0package.bat" || goto end
set "RET=0"

:end
if not "%RET%"=="0" echo ERROR: Build failed!
if not defined CI pause
endlocal & exit /b %RET%

:SubVSPath
for /f "delims=" %%A in ('"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -property installationPath -latest -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64') do set "VS_PATH=%%A"
exit /b

rem %1 = VsDevCmd arch, %2 = PLATFORM, %3 = directory
:SubBuild
setlocal
call "%VS_PATH%\Common7\Tools\VsDevCmd.bat" -no_logo -arch=%1 -host_arch=amd64 || exit /b 1
cd /d "%~dp0%3" || exit /b 1
if "%2"=="x64" set "NMAKE_ARGS=CPU=AMD64 MY_CPU=MY_CPU_AMD64"
nmake /nologo /f makefile MY_STATIC_LINK=1 PLATFORM=%2 %NMAKE_ARGS% || exit /b 1
exit /b 0
