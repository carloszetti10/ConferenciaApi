@echo off
cd /d "%~dp0"
if not exist lib\api mkdir lib\api
if not exist lib\service mkdir lib\service
if not exist lib\manager mkdir lib\manager
if not exist bin mkdir bin
set Z=libs\zeoslib\src
set FPC=C:\lazarus\fpc\3.2.2\bin\x86_64-win64\fpc.exe

echo Compilando API Console (NortesysConferenciaApi.exe)...
"%FPC%" -Pi386 -Twin32 -Mdelphi -O1 -FUlib\api -FEbin ^
  -FuControllers -FuServices -FuRepositories -FuModels -FuDTOs ^
  -FuMiddleware -FuSecurity -FuInfrastructure -FuUtils ^
  -Fulibs\horse\src -Fulibs\horse-cors\src ^
  -Fu%Z%\component -Fu%Z%\core -Fu%Z%\dbc -Fu%Z%\parsesql -Fu%Z%\plain ^
  -Fi%Z% -Filibs\horse\src ^
  NortesysConferenciaApi.lpr
if errorlevel 1 exit /b 1

echo Compilando Servico Windows (NortesysConferenciaService.exe)...
"%FPC%" -Pi386 -Twin32 -Mdelphi -O1 -FUlib\service -FEbin ^
  -FuControllers -FuServices -FuRepositories -FuModels -FuDTOs ^
  -FuMiddleware -FuSecurity -FuInfrastructure -FuUtils ^
  -Fulibs\horse\src -Fulibs\horse-cors\src ^
  -Fu%Z%\component -Fu%Z%\core -Fu%Z%\dbc -Fu%Z%\parsesql -Fu%Z%\plain ^
  -Fi%Z% -Filibs\horse\src ^
  NortesysConferenciaService.lpr
if errorlevel 1 exit /b 1

echo Compilando Gerenciador Desktop (NortesysConferenciaManager.exe)...
"%FPC%" -Pi386 -Twin32 -Mdelphi -O1 -WG -FUlib\manager -FEbin ^
  -dLCL -dLCLwin32 ^
  -FuManager ^
  -FuC:\lazarus\lcl\units\i386-win32\win32 ^
  -FuC:\lazarus\lcl\units\i386-win32 ^
  -FuC:\lazarus\components\lazutils\lib\i386-win32 ^
  -FuC:\lazarus\packager\units\i386-win32 ^
  NortesysConferenciaManager.lpr
if errorlevel 1 exit /b 1

echo Compilacao concluida com sucesso em .\bin\
