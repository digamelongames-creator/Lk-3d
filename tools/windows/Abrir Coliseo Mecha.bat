@echo off
setlocal EnableDelayedExpansion
title Coliseo Mecha
rem ============================================================================
rem  Abrir Coliseo Mecha.bat  (C:\Carpeta Juego)
rem  1. Pone al dia C:\Carpeta Juego\Lk-3d con lo ultimo de main.
rem  2. Abre el prototipo del Coliseo Mecha.
rem  OJO: solo letras sin acentos (cmd se lia con ellas).
rem ============================================================================
set "REPO=%~dp0Lk-3d"
if not exist "%REPO%\.git" (
    echo No encuentro la copia del juego en %REPO%.
    echo Abre una vez "Abrir juego LastDesending.bat" y vuelve a probar.
    pause
    exit /b 1
)
echo Poniendo el juego al dia con main...
pushd "%REPO%"
git diff --quiet
if errorlevel 1 git stash push -m "cambios locales guardados por Abrir Coliseo Mecha.bat" >nul
git checkout -q main
git pull --ff-only -q
if errorlevel 1 (
    echo Lo de main no encaja con lo de aqui: se deja igual que main.
    git stash push -u -m "cambios locales guardados por Abrir Coliseo Mecha.bat" >nul
    git fetch -q origin
    git reset -q --hard origin/main
)
for /f "delims=" %%c in ('git log -1 "--format=%%h  %%s"') do echo Version: %%c
popd
if not exist "%REPO%\prototipos\coliseo-mecha\Abrir coliseo.bat" (
    echo No encuentro el Coliseo Mecha dentro del repositorio.
    pause
    exit /b 1
)
call "%REPO%\prototipos\coliseo-mecha\Abrir coliseo.bat"
