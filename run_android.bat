@echo off
title Baruradio - Android Runner
cd /d "%~dp0"

echo ===================================================
echo              BARURADIO - ANDROID RUNNER
echo ===================================================
echo.
echo Make sure your Android device is connected via USB (with USB Debugging enabled)
echo or an Android Emulator is running.
echo.

flutter devices
echo.
echo Starting Baruradio on your device...
flutter run

pause
