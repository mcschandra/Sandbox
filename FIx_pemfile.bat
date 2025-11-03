@echo off
setlocal

:: This script restricts permissions on a .pem file to match the Linux "chmod 400" requirement.
:: Only the current user (%USERNAME%) will have read access.

:: Check if the filename argument was provided
if "%~1"=="" (
    echo.
    echo ERROR: Please drag and drop the .pem file onto this script, or specify the file path.
    echo.
    echo Usage: %~nx0 your-key-name.pem
    echo.
    pause
    exit /b 1
)

set KEY_FILE="%~1"
echo.
echo ==============================================================
echo  Fixing Permissions for: %KEY_FILE%
echo  Target User: %USERNAME%
echo ==============================================================
echo.

:: 1. Reset permissions and remove explicit grants.
echo Step 1: Resetting permissions...
icacls %KEY_FILE% /reset
if errorlevel 1 (
    echo ERROR: Failed to reset permissions. Check if you are running as Administrator or if the file exists.
    pause
    exit /b 1
)

:: 2. Grant CURRENT user (R)ead permission.
echo Step 2: Granting READ access ONLY to the current user...
:: The (R) at the end means Read-only access.
icacls %KEY_FILE% /grant:r "%USERNAME%:(R)"
if errorlevel 1 (
    echo ERROR: Failed to grant read access to %USERNAME%.
    pause
    exit /b 1
)

:: 3. Disable inheritance. This removes inherited permissions from parent folders.
echo Step 3: Disabling inheritance to ensure security...
icacls %KEY_FILE% /inheritance:r

echo.
echo SUCCESS! Permissions have been restricted.
echo You can now use this key with the SSH command.
echo.

endlocal
pause
