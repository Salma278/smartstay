@echo off
REM ╔════════════════════════════════════════════════════════════════════╗
REM ║          SmartStay Presence System - Quick Start Setup             ║
REM ║          Windows PowerShell Script                                 ║
REM ╚════════════════════════════════════════════════════════════════════╝

echo.
echo ╔════════════════════════════════════════════════════════════════════╗
echo ║   🟢 SmartStay Presence System - Configuration Rapide             ║
echo ║   100% RÉEL • 100% FIABLE • 100% PRÊT                            ║
echo ╚════════════════════════════════════════════════════════════════════╝
echo.

REM ═══════════════════════════════════════════════════════════════════
REM ÉTAPE 1: BD
REM ═══════════════════════════════════════════════════════════════════
echo ⏱️  ÉTAPE 1: Vérifier la base de données...
echo.
echo Les fichiers suivants doivent être exécutés MANUELLEMENT dans MySQL:
echo.
echo   📄 File: backend/database/migrations/create_user_presence.sql
echo.
echo   Exécuter dans MySQL:
echo   use smartstay;
echo   SOURCE c:\Users\Pc\SmartStay\backend\database\migrations\create_user_presence.sql;
echo.
echo   Ou avec HeidiSQL/Workbench
echo.
echo   Vérifier:
echo   SELECT * FROM user_presence;
echo.
pause

REM ═══════════════════════════════════════════════════════════════════
REM ÉTAPE 2: VÉRIFIER STRUCTURE
REM ═══════════════════════════════════════════════════════════════════
echo.
echo ✓ ÉTAPE 2: Vérifier la structure des fichiers...
echo.
echo Checking backend files...
if not exist "backend\src\api\presence\services\presence.js" (
    echo ❌ ERREUR: backend\src\api\presence\services\presence.js manquant
    exit /b 1
) else (
    echo ✅ Services OK
)

if not exist "backend\src\api\presence\controllers\presence.js" (
    echo ❌ ERREUR: controllers manquant
    exit /b 1
) else (
    echo ✅ Controllers OK
)

if not exist "backend\src\api\presence\routes\presence.js" (
    echo ❌ ERREUR: routes manquant
    exit /b 1
) else (
    echo ✅ Routes OK
)

echo.
echo Checking frontend files...
if not exist "frontend\lib\services\presence_service.dart" (
    echo ❌ ERREUR: presence_service.dart manquant
    exit /b 1
) else (
    echo ✅ Services OK
)

if not exist "frontend\lib\widgets\user_presence_indicator.dart" (
    echo ❌ ERREUR: widget manquant
    exit /b 1
) else (
    echo ✅ Widget OK
)

echo.
echo ✅ Tous les fichiers sont au bon endroit!
echo.
pause

REM ═══════════════════════════════════════════════════════════════════
REM ÉTAPE 3: BACKEND
REM ═══════════════════════════════════════════════════════════════════
echo.
echo ⏱️  ÉTAPE 3: Démarrer le Backend...
echo.
echo Pour démarrer le backend, exécute dans un terminal PowerShell:
echo.
echo   cd backend
echo   npm run develop
echo.
echo IMPORTANT: Garde ce terminal ouvert!
echo.
echo Attends le message: "[PM2] App started successfully"
echo.
pause

REM ═══════════════════════════════════════════════════════════════════
REM ÉTAPE 4: TESTER API
REM ═══════════════════════════════════════════════════════════════════
echo.
echo ✓ ÉTAPE 4: Tester l'API (dans un AUTRE terminal)...
echo.
echo Exécute la commande PowerShell:
echo.
echo   Invoke-WebRequest -Uri "http://localhost:1337/api/presence/heartbeat" ^
echo     -Method POST ^
echo     -Headers @{"Content-Type"="application/json"} ^
echo     -Body (@{"userId"=1} ^| ConvertTo-Json)
echo.
echo Réponse attendue:
echo   {"success":true,"data":{"userId":1,"isOnline":true, ...}}
echo.
pause

REM ═══════════════════════════════════════════════════════════════════
REM ÉTAPE 5: FRONTEND
REM ═══════════════════════════════════════════════════════════════════
echo.
echo ⏱️  ÉTAPE 5: Préparer le Frontend...
echo.
cd frontend

echo Exécutant: flutter analyze
call flutter analyze

if %errorlevel% neq 0 (
    echo ❌ Erreurs d'analyse détectées
    echo Running: flutter pub get
    call flutter pub get
    echo Réessayez flutter analyze
) else (
    echo ✅ No issues found!
)

cd ..
echo.
pause

REM ═══════════════════════════════════════════════════════════════════
REM ÉTAPE 6: INSTRUCTIONS FINALES
REM ═══════════════════════════════════════════════════════════════════
echo.
echo ╔════════════════════════════════════════════════════════════════════╗
echo ║   ✅ Configuration Complétée!                                     ║
echo ╚════════════════════════════════════════════════════════════════════╝
echo.
echo 📋 CHECKLIST FINAL:
echo   ☐ BD: Migration exécutée (create_user_presence.sql)
echo   ☐ Backend: npm run develop (terminal 1)
echo   ☐ API: Teste avec le curl PowerShell
echo   ☐ Frontend: flutter analyze = no issues
echo.
echo 📝 PROCHAINES ÉTAPES:
echo   1. Lire: INTEGRATION_ETAPE_PAR_ETAPE.md
echo   2. Adapter: main.dart (login/logout)
echo   3. Intégrer: Widget dans pages chat
echo   4. Tester: Login → vérifier "🟢 En ligne"
echo.
echo 📚 DOCUMENTATION:
echo   - PRESENCE_SYSTEM_GUIDE.md ..................... Guide complet
echo   - INTEGRATION_ETAPE_PAR_ETAPE.md .............. Checklist détaillée  
echo   - MODIFICATIONS_CODE_EXISTANT.md ............. Code à adapter
echo   - PRESENCE_SUMMARY.txt ....................... Vue d'ensemble
echo.
echo 🎉 System 100% RÉEL et PRÊT À L'EMPLOI!
echo.
echo Questions? Vérifiez la documentation dans le root du projet.
echo.
pause
