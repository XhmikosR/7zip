@echo off
rem Creates the 7za zip and the installer in dist, build.bat runs this after compiling
setlocal

cd /d "%~dp0" || exit /b 1

set "BUNDLES=CPP\7zip\Bundles"
set "UI=CPP\7zip\UI"
set "SZ=%~dp0%BUNDLES%\Alone\x64\7za.exe"

set "VER="
for /f "tokens=3" %%A in ('findstr /c:"#define MY_VERSION_NUMBERS" C\7zVersion.h') do set "VER=%%~A"
if not defined VER echo ERROR: Version not found! & exit /b 1
set "VER_NUM=%VER:.=%"
set "ZA_NAME=7za%VER_NUM%-x64"

if not exist "%SZ%" echo ERROR: 7za.exe not found, run build.bat first! & exit /b 1
rem nmake doesn't track headers, so old binaries can survive a version bump
"%SZ%" | findstr /c:" %VER% " >nul || (echo ERROR: 7za.exe isn't %VER%, do a clean build & exit /b 1)

if exist dist rd /s /q dist
if exist dist echo ERROR: Can't delete dist! & exit /b 1
md dist\tmp\%ZA_NAME% dist\tmp\setup || exit /b 1

rem The help sources aren't public, so take the docs and translations from the official packages
curl -fsSL --proto "=https" --retry 3 -o dist\tmp\release.json "https://api.github.com/repos/ip7z/7zip/releases/tags/%VER%" || exit /b 1
call :SubDownload 7z%VER_NUM%-extra.7z extra.7z || exit /b 1
call :SubDownload 7z%VER_NUM%-x64.exe official.exe || exit /b 1
"%SZ%" x -y -bso0 -odist\tmp\%ZA_NAME% dist\tmp\extra.7z 7-zip.chm history.txt License.txt readme.txt || exit /b 1
"%SZ%" x -y -bso0 -odist\tmp\setup dist\tmp\official.exe 7-zip.chm History.txt License.txt readme.txt descript.ion Lang || exit /b 1
for %%F in (%ZA_NAME%\7-zip.chm %ZA_NAME%\history.txt %ZA_NAME%\License.txt %ZA_NAME%\readme.txt setup\7-zip.chm setup\History.txt setup\License.txt setup\readme.txt setup\descript.ion setup\Lang\en.ttt) do (
  if not exist dist\tmp\%%F echo ERROR: %%F is missing from the official package! & exit /b 1
)

rem 7za zip
copy /y %BUNDLES%\Alone\x64\7za.exe dist\tmp\%ZA_NAME%\ >nul || exit /b 1
pushd dist\tmp
"%SZ%" a -tzip -mx=9 -bso0 ..\%ZA_NAME%.zip %ZA_NAME% || exit /b 1
popd

rem installer
for %%F in (
  %UI%\Console\x64\7z.exe
  %UI%\Explorer\x64\7-zip.dll
  %UI%\FileManager\x64\7zFM.exe
  %UI%\GUI\x64\7zG.exe
  %BUNDLES%\Format7zF\x64\7z.dll
  %BUNDLES%\SFXCon\x64\7zCon.sfx
  %BUNDLES%\SFXWin\x64\7z.sfx
) do copy /y %%F dist\tmp\setup\ >nul || (echo ERROR: Can't copy %%F & exit /b 1)
copy /y %UI%\Explorer\x86\7-zip.dll dist\tmp\setup\7-zip32.dll >nul || exit /b 1
copy /y C\Util\7zipUninstall\x64\7zipUninstall.exe dist\tmp\setup\Uninstall.exe >nul || exit /b 1

rem 7zipInstall only decodes LZMA and BCJ2, not the default LZMA2
pushd dist\tmp\setup
"%SZ%" a -t7z -mx=9 -m0=LZMA -mf=BCJ2 -bso0 ..\setup.7z * || exit /b 1
popd
copy /b C\Util\7zipInstall\x64\7zipInstall.exe + dist\tmp\setup.7z dist\7z%VER_NUM%-x64.exe >nul || exit /b 1

rd /s /q dist\tmp
"%SZ%" t -bso0 dist\%ZA_NAME%.zip || exit /b 1
"%SZ%" t -bso0 dist\7z%VER_NUM%-x64.exe || exit /b 1

echo Created:
dir /b dist
exit /b 0

rem Downloads a release asset and checks it against the SHA-256 published by GitHub
rem %1 = asset name, %2 = output name
:SubDownload
setlocal
rem only a well-formed digest is accepted, cmd would run parts of a malicious one
rem a value inherited from PowerShell 7 breaks the cmdlets in powershell.exe
set "PSModulePath="
set "EXPECTED="
set "ACTUAL="
for /f "delims=" %%A in ('powershell -NoProfile -Command "@(((Get-Content -Raw dist\tmp\release.json | ConvertFrom-Json).assets | Where-Object name -eq '%1').digest) -match '^sha256:[0-9a-f]{64}$'"') do set "EXPECTED=%%A"
if not defined EXPECTED echo ERROR: No checksum found for %1! & exit /b 1

curl -fsSL --proto "=https" --retry 3 -o dist\tmp\%2 "https://github.com/ip7z/7zip/releases/download/%VER%/%1" || exit /b 1
for /f "skip=1 delims=" %%A in ('certutil -hashfile dist\tmp\%2 SHA256') do if not defined ACTUAL set "ACTUAL=sha256:%%A"
if /i not "%ACTUAL%"=="%EXPECTED%" (
  echo ERROR: Checksum mismatch for %1!
  echo   expected %EXPECTED%
  echo   actual   %ACTUAL%
  exit /b 1
)
echo %1: checksum OK
exit /b 0
