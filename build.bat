@echo off
setlocal EnableExtensions

rem ===========================================================================
rem  FB Clipboard Manager -- build script
rem
rem  Usage:   build.bat           (release, optimized)
rem           build.bat debug     (no optimization, runtime error checking)
rem
rem  Output:  bin\clipmgr.exe     (32-bit Windows GUI executable, tray app)
rem
rem  Override the compiler location with:  set FBC=D:\FreeBASIC\fbc.exe
rem ===========================================================================

set "ROOT=%~dp0"
if "%ROOT:~-1%"=="\" set "ROOT=%ROOT:~0,-1%"

if not defined FBC set "FBC=C:\Program Files (x86)\FreeBASIC\fbc.exe"
if not exist "%FBC%" set "FBC=fbc"

set "SRC=%ROOT%\src"
set "RES=%ROOT%\res"
set "OUT=%ROOT%\bin"

set "OPT=-O 2"
set "DBG="
if /i "%~1"=="debug" (
    set "OPT=-O 0"
    set "DBG=-g -exx"
)

if not exist "%OUT%" mkdir "%OUT%"

rem GoRC (invoked by fbc for the .rc) resolves binary resource paths against the
rem working directory -> always build from the project root.
pushd "%ROOT%"

echo [build] compiler : %FBC%
echo [build] target   : %OUT%\clipmgr.exe

"%FBC%" -s gui %OPT% %DBG% -w all ^
    "%SRC%\main.bas" ^
    "%SRC%\app.bas" ^
    "%SRC%\cliphist.bas" ^
    "%SRC%\clipboard.bas" ^
    "%SRC%\tray.bas" ^
    "%SRC%\fbwin32.bas" ^
    "%RES%\app.rc" ^
    -l comctl32 -l comdlg32 -l shell32 -l advapi32 ^
    -x "%OUT%\clipmgr.exe"

if errorlevel 1 (
    echo.
    echo [build] *** FAILED ***
    popd
    exit /b 1
)

for %%F in ("%OUT%\clipmgr.exe") do echo [build] OK - %%~zF bytes

popd
endlocal
exit /b 0
