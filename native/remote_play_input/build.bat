@echo off
:: Builds datafiles\remote_play_input.dll (x64) from remote_play_input.cpp.
::
:: Needs: Visual Studio 2022 or "Build Tools for Visual Studio 2022" with the "Desktop development with C++" workload,
:: and the Steamworks SDK (1.62 or newer). The SDK path defaults to %USERPROFILE%\SteamworksSDK\sdk;
:: set STEAMWORKS_SDK to override it.
setlocal

set "HERE=%~dp0"
set "OUT_DIR=%HERE%..\..\datafiles"
set "OBJ_DIR=%HERE%build"
if "%STEAMWORKS_SDK%"=="" set "STEAMWORKS_SDK=%USERPROFILE%\SteamworksSDK\sdk"

if not exist "%STEAMWORKS_SDK%\public\steam\isteamremoteplay.h" (
	echo Steamworks SDK not found at "%STEAMWORKS_SDK%". Set STEAMWORKS_SDK to the folder containing "public" and "redistributable_bin".
	exit /b 1
)

:: find the newest Visual Studio install that has the C++ toolset
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" (
	echo Visual Studio / Build Tools not found. Install "Build Tools for Visual Studio 2022" with the C++ workload.
	exit /b 1
)
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VS_PATH=%%i"
if "%VS_PATH%"=="" (
	echo No Visual Studio install with the C++ x64 toolset was found.
	exit /b 1
)
:: vcvars64 looks for vswhere on PATH itself and complains (harmlessly) when it isn't there
set "PATH=%PATH%;%ProgramFiles(x86)%\Microsoft Visual Studio\Installer"
call "%VS_PATH%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1

if not exist "%OBJ_DIR%" mkdir "%OBJ_DIR%"

cl /nologo /LD /O2 /EHsc /std:c++17 /MT ^
	/I "%STEAMWORKS_SDK%\public" ^
	/Fo"%OBJ_DIR%\\" ^
	"%HERE%remote_play_input.cpp" ^
	/link "%STEAMWORKS_SDK%\redistributable_bin\win64\steam_api64.lib" ^
	/OUT:"%OUT_DIR%\remote_play_input.dll" ^
	/IMPLIB:"%OBJ_DIR%\remote_play_input.lib" ^
	/PDB:"%OBJ_DIR%\remote_play_input.pdb"
if errorlevel 1 exit /b 1

:: the linker drops its .exp next to the import library, but clean up any strays that land beside the dll
del /q "%OUT_DIR%\remote_play_input.exp" "%OUT_DIR%\remote_play_input.lib" 2>nul

echo Built "%OUT_DIR%\remote_play_input.dll"
endlocal
