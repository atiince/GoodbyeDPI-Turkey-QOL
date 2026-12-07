@ECHO OFF
REM GoodbyeDPI Turkiye Paneli'ni acar. Ilk calistirmada masaustune kisayol olusturur.
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0GoodbyeDPI-Panel.ps1"
