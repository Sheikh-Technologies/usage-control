@echo off
setlocal
cd /d "%~dp0"

set "PYCMD=python"
where py >nul 2>nul && set "PYCMD=py -3"

rem Start local 127.0.0.1 server silently if not already listening on 8765
powershell -NoProfile -Command "try { (New-Object Net.Sockets.TcpClient('127.0.0.1', 8765)).Close(); exit 0 } catch { exit 1 }"
if errorlevel 1 (
    start "" /B %PYCMD% "%~dp0usage_control.py" --serve --port 8765 >nul 2>&1
    timeout /t 1 /nobreak >nul
)

rem Open in standalone desktop app window (Edge or Chrome), fallback to default browser
set "EDGE=%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe"
if not exist "%EDGE%" set "EDGE=%ProgramFiles%\Microsoft\Edge\Application\msedge.exe"
set "CHROME=%ProgramFiles%\Google\Chrome\Application\chrome.exe"

if exist "%EDGE%" (
    start "" "%EDGE%" --app=http://127.0.0.1:8765 --window-size=620,640
) else if exist "%CHROME%" (
    start "" "%CHROME%" --app=http://127.0.0.1:8765 --window-size=620,640
) else (
    start "" "http://127.0.0.1:8765"
)
endlocal
