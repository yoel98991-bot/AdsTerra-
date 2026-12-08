@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul
title Agua Light - Generador Seguro de Keystore (Local)
cd /d "%~dp0"

set "REPO=yoel98991-bot/AdsTerra-"
set "OUT_DIR=%~dp0keystore-privado"
set "KS_FILE=%OUT_DIR%\agualight-upload.keystore"
set "TXT_FILE=%OUT_DIR%\DATOS-KEYSTORE-NO-SUBIR.txt"

echo ============================================================================
echo   AGUA LIGHT - KEYSTORE Y SECRETOS DE GITHUB (100%% LOCAL Y PRIVADO)
echo ============================================================================
echo.

set "KEYTOOL="
for /f "usebackq delims=" %%i in (`where keytool 2^>nul`) do (
  if not defined KEYTOOL set "KEYTOOL=%%i"
)
if not defined KEYTOOL if exist "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" (
  set "KEYTOOL=C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe"
)
if not defined KEYTOOL if exist "C:\Program Files\Android\Android Studio\jre\bin\keytool.exe" (
  set "KEYTOOL=C:\Program Files\Android\Android Studio\jre\bin\keytool.exe"
)

if not defined KEYTOOL (
  echo ERROR: No se encontro keytool.exe en el sistema.
  echo Instala Java JDK o Android Studio e intenta de nuevo.
  pause
  exit /b 1
)

if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"

if exist "%KS_FILE%" if exist "%TXT_FILE%" (
  echo Se encontro un Keystore existente en:
  echo   "%KS_FILE%"
  echo.
  set "ACCION=U"
  set /p "ACCION=[U] Usar este Keystore y subir secretos a GitHub  /  [N] Generar uno nuevo [U/N]: "
  if /i "!ACCION!"=="U" goto :load_existing
  if /i not "!ACCION!"=="N" (
    echo Operacion cancelada.
    pause
    exit /b 0
  )
  del /f /q "%KS_FILE%" >nul 2>&1
)

set "KEY_ALIAS="
set /p "KEY_ALIAS=Alias de la llave (Enter para 'agualight'): "
if not defined KEY_ALIAS set "KEY_ALIAS=agualight"

set "KS_PASS="
set /p "KS_PASS=Contrasena del Keystore (Enter para generar una segura automaticamente): "
if not defined KS_PASS (
  for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "$chars='ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'; $bytes=New-Object byte[] 20; [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes); -join ($bytes | ForEach-Object { $chars[$_ %% $chars.Length] })"`) do set "KS_PASS=%%i"
)

if not defined KS_PASS (
  echo ERROR: No se pudo generar la contrasena.
  pause
  exit /b 1
)

echo.
echo [1/3] Generando archivo Keystore...
"%KEYTOOL%" -genkeypair -v -keystore "%KS_FILE%" -alias "%KEY_ALIAS%" -keyalg RSA -keysize 2048 -validity 10000 -storepass "%KS_PASS%" -keypass "%KS_PASS%" -dname "CN=Agua Light, OU=Mobile, O=Agua Light, L=Santa Cruz, ST=Santa Cruz, C=BO"
if errorlevel 1 (
  echo.
  echo ERROR: Fallo la creacion del keystore.
  pause
  exit /b 1
)

echo.
echo [2/3] Codificando Keystore a Base64 y creando archivo .txt...
set "PS_KS_FILE=%KS_FILE%"
set "PS_TXT_FILE=%TXT_FILE%"
set "PS_KEYTOOL=%KEYTOOL%"
set "PS_KEY_ALIAS=%KEY_ALIAS%"
set "PS_KS_PASS=%KS_PASS%"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($env:PS_KS_FILE));" ^
  "$info = & $env:PS_KEYTOOL -list -v -keystore $env:PS_KS_FILE -alias $env:PS_KEY_ALIAS -storepass $env:PS_KS_PASS 2>&1 | Out-String;" ^
  "$content = @(" ^
  "  '===================================================================='," ^
  "  'AGUA LIGHT - SECRETOS PARA GITHUB ACTIONS Y PLAY STORE'," ^
  "  'NO SUBAS ESTE ARCHIVO NI EL .KEYSTORE A GITHUB NI LOS COMPARTAS'," ^
  "  '===================================================================='," ^
  "  ''," ^
  "  'KEY_ALIAS:'," ^
  "  $env:PS_KEY_ALIAS," ^
  "  ''," ^
  "  'KEYSTORE_PASSWORD:'," ^
  "  $env:PS_KS_PASS," ^
  "  ''," ^
  "  'KEYSTORE_BASE64:'," ^
  "  $b64," ^
  "  ''," ^
  "  '===================================================================='," ^
  "  'HUELLAS DIGITALES (SHA-1 / SHA-256 para Firebase):'," ^
  "  '===================================================================='," ^
  "  $info" ^
  ") -join [Environment]::NewLine;" ^
  "[IO.File]::WriteAllText($env:PS_TXT_FILE, $content, [Text.Encoding]::UTF8)"

if errorlevel 1 (
  echo ERROR: No se pudo generar el archivo .txt.
  pause
  exit /b 1
)

echo.
echo [3/3] Archivos generados correctamente:
echo   - Keystore: "%KS_FILE%"
echo   - TXT:      "%TXT_FILE%"
echo.
goto :ask_upload

:load_existing
set "PS_TXT_FILE=%TXT_FILE%"
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "$lines = Get-Content $env:PS_TXT_FILE; $idx = [Array]::IndexOf($lines, 'KEY_ALIAS:'); if ($idx -ge 0) { $lines[$idx + 1] }"`) do set "KEY_ALIAS=%%i"
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "$lines = Get-Content $env:PS_TXT_FILE; $idx = [Array]::IndexOf($lines, 'KEYSTORE_PASSWORD:'); if ($idx -ge 0) { $lines[$idx + 1] }"`) do set "KS_PASS=%%i"
set "PS_KS_FILE=%KS_FILE%"

if not defined KEY_ALIAS (
  echo ERROR: No se pudo leer KEY_ALIAS desde "%TXT_FILE%".
  pause
  exit /b 1
)
if not defined KS_PASS (
  echo ERROR: No se pudo leer KEYSTORE_PASSWORD desde "%TXT_FILE%".
  pause
  exit /b 1
)
echo Datos cargados desde "%TXT_FILE%" ^(Alias: %KEY_ALIAS%^).
echo.

:ask_upload
where gh >nul 2>&1
if not errorlevel 1 (
  set /p "SUBIR_SEC=Quieres subir estos 3 secretos directo a GitHub (%REPO%) ahora? [S/N]: "
  if /i "!SUBIR_SEC!"=="S" goto :upload_secrets
  if /i "!SUBIR_SEC!"=="SI" goto :upload_secrets
)

goto :done

:upload_secrets
echo.
echo Verificando permisos en %REPO%...
set "IS_ADMIN="
for /f "usebackq delims=" %%i in (`gh api "repos/%REPO%" --jq ".permissions.admin" 2^>nul`) do set "IS_ADMIN=%%i"
if /i not "!IS_ADMIN!"=="true" (
  echo.
  echo Tu sesion actual de GitHub CLI no tiene permiso de administrador en %REPO%.
  echo Se abrira el inicio de sesion para entrar con la cuenta yoel98991-bot...
  echo.
  gh auth login -h github.com -p https -w
  if errorlevel 1 goto :secret_err
  gh auth setup-git >nul 2>&1
  set "IS_ADMIN="
  for /f "usebackq delims=" %%i in (`gh api "repos/%REPO%" --jq ".permissions.admin" 2^>nul`) do set "IS_ADMIN=%%i"
  if /i not "!IS_ADMIN!"=="true" goto :secret_err
)

echo Subiendo secretos a %REPO%...
gh secret set KEY_ALIAS --repo "%REPO%" --body "%KEY_ALIAS%"
if errorlevel 1 goto :secret_err
gh secret set KEYSTORE_PASSWORD --repo "%REPO%" --body "%KS_PASS%"
if errorlevel 1 goto :secret_err
set "TEMP_B64=%TEMP%\agualight_ks_b64.txt"
powershell -NoProfile -Command "[IO.File]::WriteAllText($env:TEMP_B64, [Convert]::ToBase64String([IO.File]::ReadAllBytes($env:PS_KS_FILE)), [Text.Encoding]::ASCII)"
gh secret set KEYSTORE_BASE64 --repo "%REPO%" < "%TEMP_B64%"
set "SEC_ERR=%ERRORLEVEL%"
del /f /q "%TEMP_B64%" >nul 2>&1
if not "%SEC_ERR%"=="0" goto :secret_err
echo.
echo Secretos guardados correctamente en %REPO%!
goto :done

:secret_err
echo.
echo AVISO: No se pudieron subir los secretos automaticamente ^(verifica que iniciaste sesion como yoel98991-bot^).
echo Puedes copiarlos manualmente desde "%TXT_FILE%".

:done
echo.
echo IMPORTANTE: Guarda una copia de seguridad de "%KS_FILE%" fuera de esta PC
echo ^(ej. Google Drive privado^). Si lo pierdes, Google Play no te dejara actualizar la app.
echo.
start "" "%OUT_DIR%"
pause
exit /b 0
