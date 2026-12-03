@echo off
title Baruradio - Build APK
cd /d "%~dp0"

echo ===================================================
echo            BUILDING BARURADIO ANDROID APK
echo ===================================================
echo.
echo Building installable Android APK package...
echo.

flutter build apk --release

if %ERRORLEVEL% equ 0 (
    echo.
    echo ===================================================
    echo  APK BUILD SUCCESSFUL!
    echo ===================================================
    echo Your APK is ready in:
    echo %~dp0build\app\outputs\flutter-apk\app-release.apk
    echo.
    explorer "%~dp0build\app\outputs\flutter-apk"
) else (
    echo.
    echo Build failed. Check the error output above.
)

pause
