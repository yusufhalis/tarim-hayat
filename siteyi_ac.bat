@echo off
rem TarimHayat sitesini bu bilgisayarda acar (gercek veritabanina baglidir).
rem   siteyi_ac.bat          hazir surumu acar, yoksa once hazirlar
rem   siteyi_ac.bat yenile   kod degistiyse siteyi yeniden hazirlayip acar
title TarimHayat sitesi
cd /d "%~dp0"
if not exist apps\web\config\uretim.json (
  echo Baglanti ayari yok: apps\web\config\uretim.json
  echo Kurulum adimlari: docs\backend\kurulum.md
  pause
  exit /b 1
)
if /i "%~1"=="yenile" goto hazirla
if exist apps\web\build\web\main.dart.js goto ac
:hazirla
rem Acik sitenin dosyalari degistirilmez: ziyaret edilen sayfa yarim kalirdi.
curl -s -m 3 http://localhost:3000/saglik 2>nul | findstr /b tamam >nul && goto oncekapat
echo Site hazirlaniyor, 1-2 dakika surebilir...
pushd apps\web
rem Windows Akilli Uygulama Denetimi, simge dosyasini kucultme programini engelleyebiliyor; o adim atlanir.
call flutter build web --release --no-wasm-dry-run --no-web-resources-cdn --no-tree-shake-icons --dart-define-from-file=config/uretim.json
if errorlevel 1 (
  popd
  echo Site hazirlanamadi. Yukaridaki iletiyi Claude'a gonder.
  pause
  exit /b 1
)
popd
:ac
rem Site oteki bir pencerede zaten aciksa ikinci kez baslatilmaz.
curl -s -m 3 http://localhost:3000/saglik 2>nul | findstr /b tamam >nul && goto acik
echo.
echo Site aciliyor: http://localhost:3000
echo Kapatmak icin bu pencereyi kapat.
echo.
rem Tarayici, site yanit vermeye baslayinca acilir (en cok 2 dakika beklenir).
start "" /b cmd /c "for /l %%i in (1,1,120) do @(curl -s -m 2 http://localhost:3000/saglik | findstr /b tamam >nul && start http://localhost:3000 && exit) & ping -n 2 127.0.0.1 >nul"
call dart run seo_gateway/bin/server.dart apps/web/build/web 3000 --config=apps/web/config/uretim.json
if errorlevel 1 echo Site acilamadi. Yukaridaki iletiyi Claude'a gonder.
pause
exit /b
:acik
echo Site zaten acik: http://localhost:3000
start http://localhost:3000
ping -n 4 127.0.0.1 >nul
exit /b
:oncekapat
echo Site su anda baska bir pencerede acik. Once o siyah pencereyi kapat, sonra yeniden dene.
pause
exit /b 1
