@echo off
REM ---------------------------------------------------------------------------
REM Startet Layrix als eigenstaendige Anwendung, ohne den Unreal-Editor.
REM
REM Die Entwicklungsversion braucht nach dem Start rund eine Minute, bis das
REM Fenster erscheint -- sie laedt Editor-Module mit. Das ist normal. Das
REM paketierte Programm (Layrix-Programm\Windows\Layrix.exe) startet in ~10 s.
REM ---------------------------------------------------------------------------

set "ENGINE=D:\Epic Games\UE_5.8\Engine\Binaries\Win64\UnrealEditor.exe"

if not exist "%ENGINE%" (
    echo Unreal Engine 5.8 nicht gefunden unter:
    echo   %ENGINE%
    echo.
    echo Pfad in dieser Datei anpassen, falls die Engine woanders liegt.
    pause
    exit /b 1
)

REM Doppelstart-Schutz: eine bereits ladende Instanz ist unsichtbar, und ein
REM zweiter Klick startet sonst eine zweite -- beide werden dann quaelend langsam.
tasklist /FI "IMAGENAME eq UnrealEditor.exe" 2>nul | find /I "UnrealEditor.exe" >nul
if not errorlevel 1 (
    echo.
    echo  ACHTUNG: Es laeuft bereits eine Unreal-/Layrix-Instanz.
    echo  Falls Layrix gerade startet: bitte warten, das erste Fenster
    echo  erscheint nach etwa einer Minute.
    echo.
    echo  Trotzdem eine WEITERE Instanz starten? Fenster schliessen = Nein.
    pause
)

echo.
echo  Layrix startet ... das Fenster erscheint nach etwa einer Minute.
echo  Dieses Konsolenfenster schliesst sich von selbst.
echo.

start "Layrix" "%ENGINE%" "%~dp0Layrix.uproject" /Game/Maps/L_Layrix -game -windowed -resx=1760 -resy=990 -nosplash

timeout /t 5 /nobreak >nul
