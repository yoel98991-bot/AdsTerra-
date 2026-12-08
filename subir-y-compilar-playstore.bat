@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul
title Agua Light - Subir cambios, compilar Play Store (AAB/APK) y descargar
cd /d "%~dp0"

rem ---------------------------------------------------------------------------
rem Configuracion del repositorio y workflow
rem ---------------------------------------------------------------------------
set "REPO=yoel98991-bot/AdsTerra-"
set "BRANCH=main"
set "WORKFLOW=build-cliente.yml"
set "ARTIFACT=Aguabol-Cliente-Release"
set "REMOTE_URL=https://github.com/%REPO%.git"
set "DIST=%~dp0dist"

echo ============================================================================
echo   AGUA LIGHT - SUBIR CAMBIOS, COMPILAR (AAB + APK) Y DESCARGAR ARTEFACTO
echo ============================================================================
echo.

where git >nul 2>&1
if errorlevel 1 goto :no_git

where gh >nul 2>&1
if errorlevel 1 goto :no_gh

gh auth status >nul 2>&1
if errorlevel 1 (
  echo No hay una sesion activa de GitHub CLI.
  echo Se abrira el inicio de sesion...
  echo.
  gh auth login
  if errorlevel 1 goto :fail
)

gh auth setup-git >nul 2>&1

rem ---------------------------------------------------------------------------
rem 1. Preparar repositorio Git local
rem ---------------------------------------------------------------------------
if not exist ".git" (
  echo [1/6] Inicializando repositorio local...
  git init -b "%BRANCH%" >nul
  if errorlevel 1 goto :fail
) else (
  echo [1/6] Repositorio local listo.
)

git remote get-url origin >nul 2>&1
if errorlevel 1 (
  git remote add origin "%REMOTE_URL%"
  if errorlevel 1 goto :fail
) else (
  git remote set-url origin "%REMOTE_URL%"
  if errorlevel 1 goto :fail
)

git config user.name >nul 2>&1
if errorlevel 1 git config user.name "Salome"

git config user.email >nul 2>&1
if errorlevel 1 git config user.email "sassdev960@gmail.com"

git config core.autocrlf true

rem ---------------------------------------------------------------------------
rem 2. Verificar conexion con GitHub
rem ---------------------------------------------------------------------------
echo [2/6] Verificando repositorio en GitHub (%REPO%)...
gh repo view "%REPO%" >nul 2>&1
if errorlevel 1 goto :no_repo

set "CAN_PUSH="
for /f "usebackq delims=" %%i in (`gh api "repos/%REPO%" --jq ".permissions.push" 2^>nul`) do set "CAN_PUSH=%%i"
if /i not "!CAN_PUSH!"=="true" (
  echo.
  echo AVISO: Tu sesion actual de GitHub CLI no tiene permiso de subida en %REPO%.
  echo Inicia sesion con la cuenta duena del repo ^(yoel98991-bot^) o agrega tu cuenta como colaborador.
  echo Abriendo inicio de sesion de GitHub CLI...
  echo.
  gh auth login -h github.com -p https -w
  if errorlevel 1 goto :fail
  gh auth setup-git >nul 2>&1
  set "CAN_PUSH="
  for /f "usebackq delims=" %%i in (`gh api "repos/%REPO%" --jq ".permissions.push" 2^>nul`) do set "CAN_PUSH=%%i"
  if /i not "!CAN_PUSH!"=="true" goto :no_push_perm
)

git fetch origin "%BRANCH%" >nul 2>&1

git rev-parse --verify HEAD >nul 2>&1
if errorlevel 1 (
  git rev-parse --verify "origin/%BRANCH%" >nul 2>&1
  if not errorlevel 1 (
    git reset --mixed "origin/%BRANCH%" >nul
    git branch --set-upstream-to="origin/%BRANCH%" "%BRANCH%" >nul 2>&1
  )
)

rem ---------------------------------------------------------------------------
rem 3. Revisar, confirmar y subir cambios
rem ---------------------------------------------------------------------------
echo [3/6] Revisando cambios locales...
git add -A
if errorlevel 1 goto :fail

set "HAS_CHANGES=0"
git diff --cached --quiet
if errorlevel 1 set "HAS_CHANGES=1"

set "UNPUSHED=0"
for /f "usebackq delims=" %%i in (`git rev-list --count "origin/%BRANCH%..HEAD" 2^>nul`) do set "UNPUSHED=%%i"

if "%HAS_CHANGES%"=="1" (
  echo.
  echo Cambios detectados para subir:
  git status --short
  echo.

  if not defined AGUA_YES (
    set /p "CONFIRM=Subir estos cambios a GitHub (%REPO%)? [S/N]: "
    if /i not "!CONFIRM!"=="S" if /i not "!CONFIRM!"=="SI" goto :cancelled
  )

  set "COMMIT_MSG="
  if not defined AGUA_YES (
    set /p "COMMIT_MSG=Mensaje del commit (Enter para mensaje automatico): "
  )
  if not defined COMMIT_MSG set "COMMIT_MSG=Actualizar Agua Light Cliente para Play Store"

  echo [4/6] Creando commit y subiendo a %BRANCH%...
  git commit -m "!COMMIT_MSG!" >nul
  if errorlevel 1 goto :fail

  git rev-parse --verify "origin/%BRANCH%" >nul 2>&1
  if not errorlevel 1 (
    git pull --rebase origin "%BRANCH%"
    if errorlevel 1 (
      echo.
      echo ERROR: No se pudieron integrar los cambios remotos.
      git rebase --abort >nul 2>&1
      goto :fail
    )
  )

  git push -u origin "%BRANCH%"
  if errorlevel 1 goto :push_fail
  set "UNPUSHED=1"
) else if not "%UNPUSHED%"=="0" (
  echo [4/6] Hay !UNPUSHED! commit^(s^) local^(es^) pendientes. Subiendo a %BRANCH%...
  git push -u origin "%BRANCH%"
  if errorlevel 1 goto :push_fail
) else (
  echo [4/6] No hay cambios nuevos pendientes. Verificando sincronizacion...
  git rev-parse --verify HEAD >nul 2>&1
  if errorlevel 1 goto :no_commits
)

for /f "usebackq delims=" %%i in (`git rev-parse HEAD`) do set "HEAD_SHA=%%i"

rem ---------------------------------------------------------------------------
rem 4. Esperar o lanzar compilacion en GitHub Actions
rem ---------------------------------------------------------------------------
echo [5/6] Esperando ejecucion de GitHub Actions (%WORKFLOW%)...
set "RUN_ID="

if not "%UNPUSHED%"=="0" (
  for /l %%n in (1,1,30) do (
    if not defined RUN_ID (
      for /f "usebackq delims=" %%i in (`gh run list --repo "!REPO!" --workflow "!WORKFLOW!" --branch "!BRANCH!" --commit "!HEAD_SHA!" --limit 1 --json databaseId --jq ".[].databaseId" 2^>nul`) do set "RUN_ID=%%i"
      if not defined RUN_ID timeout /t 2 /nobreak >nul
    )
  )
)

if not defined RUN_ID (
  if "%UNPUSHED%"=="0" (
    echo No hay cambios nuevos. Lanzando compilacion manual en GitHub Actions...
  ) else (
    echo No se detecto run automatico. Lanzando compilacion manual...
  )
  call :dispatch_and_wait
  if errorlevel 1 goto :no_run
)

echo.
echo Run en progreso: https://github.com/%REPO%/actions/runs/!RUN_ID!
echo (Puedes ver el progreso en tiempo real aqui abajo)
echo.

gh run watch !RUN_ID! --repo "%REPO%" --interval 10 --exit-status
if errorlevel 1 goto :build_failed

rem ---------------------------------------------------------------------------
rem 5. Descargar artefactos (.aab y .apk)
rem ---------------------------------------------------------------------------
echo.
echo [6/6] Descargando artefactos (%ARTIFACT%)...
set "ART_DIR=%TEMP%\agualight-release-!RUN_ID!"
if exist "!ART_DIR!" rmdir /s /q "!ART_DIR!"

set "ART_OK=0"
for /l %%n in (1,1,15) do (
  if "!ART_OK!"=="0" (
    if exist "!ART_DIR!" rmdir /s /q "!ART_DIR!"
    gh run download !RUN_ID! --repo "%REPO%" --name "%ARTIFACT%" --dir "!ART_DIR!" >nul 2>&1
    if not errorlevel 1 (
      set "ART_OK=1"
    ) else (
      timeout /t 2 /nobreak >nul
    )
  )
)

if "!ART_OK!"=="0" goto :artifact_fail

set "AAB_SRC="
set "APK_SRC="
for /r "!ART_DIR!" %%f in (*.aab) do (
  if not defined AAB_SRC set "AAB_SRC=%%f"
)
for /r "!ART_DIR!" %%f in (*.apk) do (
  if not defined APK_SRC set "APK_SRC=%%f"
)

if not defined AAB_SRC if not defined APK_SRC goto :artifact_fail

if not exist "%DIST%" mkdir "%DIST%"
if errorlevel 1 goto :fail

for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmm"`) do set "STAMP=%%i"
if not defined STAMP set "STAMP=latest"

if defined AAB_SRC (
  copy /y "!AAB_SRC!" "%DIST%\AguaLight-PlayStore-!STAMP!.aab" >nul
  copy /y "!AAB_SRC!" "%DIST%\AguaLight-PlayStore.aab" >nul
)
if defined APK_SRC (
  copy /y "!APK_SRC!" "%DIST%\AguaLight-Pruebas-!STAMP!.apk" >nul
  copy /y "!APK_SRC!" "%DIST%\AguaLight-Pruebas.apk" >nul
)

rmdir /s /q "!ART_DIR!" >nul 2>&1

echo.
echo ============================================================================
echo   COMPILACION Y DESCARGA COMPLETADAS
echo ============================================================================
if defined AAB_SRC (
  echo   Play Store ^(AAB^): %DIST%\AguaLight-PlayStore.aab
  echo   Historico  ^(AAB^): %DIST%\AguaLight-PlayStore-!STAMP!.aab
)
if defined APK_SRC (
  echo   Pruebas    ^(APK^): %DIST%\AguaLight-Pruebas.apk
)
echo.
echo   Run: https://github.com/%REPO%/actions/runs/!RUN_ID!
echo ============================================================================
echo.

if not defined AGUA_NO_PAUSE (
  start "" "%DIST%"
  pause
)
exit /b 0

rem ---------------------------------------------------------------------------
rem Subrutinas
rem ---------------------------------------------------------------------------
:dispatch_and_wait
gh workflow run "%WORKFLOW%" --repo "%REPO%" --ref "%BRANCH%"
if errorlevel 1 exit /b 1

set "RUN_ID="
for /l %%n in (1,1,25) do (
  if not defined RUN_ID (
    set "LATEST_ID="
    set "LATEST_STATUS="
    for /f "usebackq delims=" %%i in (`gh run list --repo "!REPO!" --workflow "!WORKFLOW!" --branch "!BRANCH!" --limit 1 --json databaseId --jq ".[0].databaseId" 2^>nul`) do set "LATEST_ID=%%i"
    for /f "usebackq delims=" %%i in (`gh run list --repo "!REPO!" --workflow "!WORKFLOW!" --branch "!BRANCH!" --limit 1 --json status --jq ".[0].status" 2^>nul`) do set "LATEST_STATUS=%%i"
    if /i not "!LATEST_STATUS!"=="completed" if defined LATEST_ID set "RUN_ID=!LATEST_ID!"
    if not defined RUN_ID timeout /t 2 /nobreak >nul
  )
)
if not defined RUN_ID exit /b 1
exit /b 0

rem ---------------------------------------------------------------------------
rem Errores
rem ---------------------------------------------------------------------------
:no_git
echo.
echo ERROR: Git no esta instalado o no esta en el PATH.
echo Descargalo desde https://git-scm.com/download/win
goto :end

:no_gh
echo.
echo ERROR: GitHub CLI ^(gh^) no esta instalado o no esta en el PATH.
echo Descargalo desde https://cli.github.com/
goto :end

:no_repo
echo.
echo ERROR: No se pudo acceder al repositorio %REPO%.
echo Verifica que exista y que tu cuenta tenga permisos.
goto :end

:no_push_perm
echo.
echo ERROR: La cuenta activa en GitHub CLI sigue sin permiso de escritura en %REPO%.
echo Ejecuta "gh auth login" con yoel98991-bot o agrega tu usuario como colaborador en GitHub.
goto :end

:no_commits
echo.
echo ERROR: No hay archivos o commits en la rama local.
goto :end

:push_fail
echo.
echo ERROR: No se pudieron subir los cambios a GitHub.
echo Revisa tu conexion y tus permisos.
goto :end

:no_run
echo.
echo ERROR: No se pudo iniciar o detectar la compilacion en GitHub Actions.
goto :end

:build_failed
echo.
echo ERROR: La compilacion fallo en GitHub Actions.
echo Si es la primera vez en este repo, verifica que esten configurados los secretos:
echo   KEYSTORE_BASE64, KEYSTORE_PASSWORD y KEY_ALIAS
echo Revisa los detalles en:
echo https://github.com/%REPO%/actions/runs/!RUN_ID!
goto :end

:artifact_fail
echo.
echo ERROR: La compilacion termino, pero no se pudo descargar el artefacto %ARTIFACT%.
echo Revisa el run en:
echo https://github.com/%REPO%/actions/runs/!RUN_ID!
goto :end

:cancelled
echo.
echo Operacion cancelada. No se subio nada.
goto :end

:fail
echo.
echo ERROR: La operacion no pudo completarse.
goto :end

:end
echo.
if not defined AGUA_NO_PAUSE pause
exit /b 1
