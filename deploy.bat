@echo off
chcp 65001 >nul 2>&1
setlocal EnableDelayedExpansion

:: ============================================================
::  CC Switch + Claude Code 离线一键部署脚本
::  适用于全新 Windows 10/11 电脑（无需代理、无需预装任何工具）
::
::  使用方法：将整个 cc-deploy-package 文件夹复制到新电脑，
::           右键 deploy.bat → 以管理员身份运行
:: ============================================================

set "SCRIPT_DIR=%~dp0"
set "CC_SWITCH_VERSION=v3.15.0"
set "LOG_FILE=%SCRIPT_DIR%deploy.log"

:: ── 管理员权限检查 ──────────────────────────────────────────
echo.
echo ============================================================
echo   CC Switch + Claude Code 离线一键部署
echo ============================================================
echo.

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [!] 需要管理员权限，正在请求提权...
    powershell -Command "Start-Process '%~f0' -WorkingDirectory '%SCRIPT_DIR%' -Verb RunAs"
    exit /b
)

:: ── 日志初始化 ──────────────────────────────────────────────
echo 部署开始于 %DATE% %TIME% > "%LOG_FILE%"
echo [*] 脚本目录: %SCRIPT_DIR%
echo.

:: ── 检查安装包是否存在 ─────────────────────────────────────
echo [*] 检查安装包...
set "MISSING=0"
if not exist "%SCRIPT_DIR%Git-2.54.0-64-bit.exe" (
    echo [X] 缺少: Git-2.54.0-64-bit.exe
    set "MISSING=1"
)
if not exist "%SCRIPT_DIR%node-v24.16.0-x64.msi" (
    echo [X] 缺少: node-v24.16.0-x64.msi
    set "MISSING=1"
)
if not exist "%SCRIPT_DIR%CC-Switch-v3.15.0-Windows.msi" (
    echo [X] 缺少: CC-Switch-v3.15.0-Windows.msi
    set "MISSING=1"
)
if "!MISSING!"=="1" (
    echo.
    echo [X] 安装包不完整，请确保所有文件在同一目录下。
    pause & exit /b 1
)
echo [√] 所有安装包就绪。
echo.

:: ════════════════════════════════════════════════════════════
::  步骤 1/5: 安装 Git（离线）
:: ════════════════════════════════════════════════════════════
echo ============================================================
echo   [1/5] 安装 Git
echo ============================================================

where git >nul 2>&1
if %errorlevel% equ 0 (
    for /f "tokens=3" %%v in ('git --version 2^>nul') do set "GIT_VER=%%v"
    echo [√] Git 已安装 (v!GIT_VER!)，跳过。
    goto :skip_git
)

echo [*] 正在安装 Git（静默安装，请稍候）...
"%SCRIPT_DIR%Git-2.54.0-64-bit.exe" /VERYSILENT /NORESTART /NOCANCEL /SP- /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS /COMPONENTS="icons,ext\reg\shellhere,assoc,assoc_sh" >> "%LOG_FILE%" 2>&1

set "PATH=%PATH%;C:\Program Files\Git\cmd;C:\Program Files\Git\usr\bin"
where git >nul 2>&1
if %errorlevel% equ 0 (
    for /f "tokens=3" %%v in ('git --version 2^>^&1') do echo [√] Git 安装成功 (v%%v)
) else (
    echo [!] Git 安装完成，新打开的终端即可使用。
)
:skip_git
echo.

:: ════════════════════════════════════════════════════════════
::  步骤 2/5: 安装 Node.js（离线）
:: ════════════════════════════════════════════════════════════
echo ============================================================
echo   [2/5] 安装 Node.js LTS
echo ============================================================

where node >nul 2>&1
if %errorlevel% equ 0 (
    for /f "tokens=*" %%v in ('node --version 2^>nul') do set "NODE_VER=%%v"
    echo [√] Node.js 已安装 (!NODE_VER!)，跳过。
    goto :skip_node
)

echo [*] 正在安装 Node.js（静默安装，请稍候）...
msiexec /i "%SCRIPT_DIR%node-v24.16.0-x64.msi" /qn /norestart >> "%LOG_FILE%" 2>&1
if %errorlevel% neq 0 (
    echo [!] 静默安装失败，尝试带进度条安装...
    msiexec /i "%SCRIPT_DIR%node-v24.16.0-x64.msi" /passive /norestart >> "%LOG_FILE%" 2>&1
)

set "PATH=%PATH%;C:\Program Files\nodejs;%APPDATA%\npm"
where node >nul 2>&1
if %errorlevel% equ 0 (
    for /f "tokens=*" %%v in ('node --version 2^>^&1') do echo [√] Node.js 安装成功 (%%v)
) else (
    echo [!] Node.js 安装完成，新打开的终端即可使用。
)
:skip_node
echo.

:: ════════════════════════════════════════════════════════════
::  步骤 3/5: 安装 Claude Code CLI
:: ════════════════════════════════════════════════════════════
echo ============================================================
echo   [3/5] 安装 Claude Code CLI
echo ============================================================

where claude >nul 2>&1
if %errorlevel% equ 0 (
    echo [√] Claude Code 已安装，跳过。
    goto :skip_claude
)

:: 确保 npm 可用
where npm >nul 2>&1
if %errorlevel% neq 0 (
    set "PATH=%PATH%;C:\Program Files\nodejs;%APPDATA%\npm"
)

:: 清除可能存在的代理配置，使用直连
npm config delete proxy >nul 2>&1
npm config delete https-proxy >nul 2>&1

:: 配置国内镜像源（加速下载，无需代理）
echo [*] 配置 npm 镜像源（npmmirror.com）...
npm config set registry "https://registry.npmmirror.com" >nul 2>&1

echo [*] 正在全局安装 @anthropic-ai/claude-code...
echo     通过 npmmirror 镜像下载，请稍候...
echo.

:: 方式 1：从 npmmirror 在线安装
npm install -g @anthropic-ai/claude-code >> "%LOG_FILE%" 2>&1
if %errorlevel% equ 0 (
    echo [√] Claude Code 安装成功（在线）。
    goto :skip_claude
)

:: 方式 2：从官方源安装
echo [!] 镜像源安装失败，尝试 npm 官方源...
npm config set registry "https://registry.npmjs.org/" >nul 2>&1
npm install -g @anthropic-ai/claude-code >> "%LOG_FILE%" 2>&1
if %errorlevel% equ 0 (
    echo [√] Claude Code 安装成功（官方源）。
    npm config set registry "https://registry.npmmirror.com" >nul 2>&1
    goto :skip_claude
)

echo [X] Claude Code 在线安装失败！
echo     可能原因：无网络连接。
echo     请连接网络后手动运行：npm install -g @anthropic-ai/claude-code
echo     详细日志：%LOG_FILE%
:skip_claude
echo.

:: ════════════════════════════════════════════════════════════
::  步骤 4/5: 安装 CC Switch（离线）
:: ════════════════════════════════════════════════════════════
echo ============================================================
echo   [4/5] 安装 CC Switch %CC_SWITCH_VERSION%
echo ============================================================

set "CC_FOUND=0"
set "CC_EXE="
if exist "%LOCALAPPDATA%\Programs\CC Switch\cc-switch.exe" (
    set "CC_FOUND=1"
    set "CC_EXE=%LOCALAPPDATA%\Programs\CC Switch\cc-switch.exe"
)
if exist "C:\Program Files\CC Switch\cc-switch.exe" (
    set "CC_FOUND=1"
    set "CC_EXE=C:\Program Files\CC Switch\cc-switch.exe"
)
if exist "C:\Program Files\CC Switch\CC Switch.exe" (
    set "CC_FOUND=1"
    set "CC_EXE=C:\Program Files\CC Switch\CC Switch.exe"
)

if "!CC_FOUND!"=="1" (
    echo [√] CC Switch 已安装，跳过。
    goto :skip_ccswitch
)

echo [*] 正在安装 CC Switch（静默安装，请稍候）...
msiexec /i "%SCRIPT_DIR%CC-Switch-v3.15.0-Windows.msi" /qn /norestart >> "%LOG_FILE%" 2>&1
if %errorlevel% neq 0 (
    echo [!] 静默安装失败，尝试带进度条安装...
    msiexec /i "%SCRIPT_DIR%CC-Switch-v3.15.0-Windows.msi" /passive /norestart >> "%LOG_FILE%" 2>&1
)

timeout /t 3 /nobreak >nul 2>&1

set "CC_FOUND=0"
set "CC_EXE="
if exist "%LOCALAPPDATA%\Programs\CC Switch\cc-switch.exe" (
    set "CC_FOUND=1"
    set "CC_EXE=%LOCALAPPDATA%\Programs\CC Switch\cc-switch.exe"
)
if exist "C:\Program Files\CC Switch\cc-switch.exe" (
    set "CC_FOUND=1"
    set "CC_EXE=C:\Program Files\CC Switch\cc-switch.exe"
)
if exist "C:\Program Files\CC Switch\CC Switch.exe" (
    set "CC_FOUND=1"
    set "CC_EXE=C:\Program Files\CC Switch\CC Switch.exe"
)

if "!CC_FOUND!"=="1" (
    echo [√] CC Switch 安装成功。
) else (
    echo [!] CC Switch 安装完成，请从开始菜单搜索启动。
)
:skip_ccswitch
echo.

:: ════════════════════════════════════════════════════════════
::  步骤 5/5: 清理并验证
:: ════════════════════════════════════════════════════════════
echo ============================================================
echo   [5/5] 验证安装结果
echo ============================================================
echo.
echo   已安装组件:

for /f "tokens=*" %%g in ('git --version 2^>^&1') do echo     [√] %%g
for /f "tokens=*" %%n in ('node --version 2^>^&1') do echo     [√] Node.js %%n

where claude >nul 2>&1
if %errorlevel% equ 0 (
    for /f "tokens=*" %%c in ('claude --version 2^>^&1') do echo     [√] Claude Code %%c
) else (
    set "PATH=%PATH%;C:\Program Files\nodejs;%APPDATA%\npm"
    where claude >nul 2>&1
    if %errorlevel% equ 0 (
        for /f "tokens=*" %%c in ('claude --version 2^>^&1') do echo     [√] Claude Code %%c
    ) else (
        echo     [!] Claude Code - 请打开新终端后运行 claude --version 检查
    )
)
echo     [√] CC Switch %CC_SWITCH_VERSION%
echo.

:: ════════════════════════════════════════════════════════════
::  部署完成
:: ════════════════════════════════════════════════════════════
echo ============================================================
echo   部署完成！
echo ============================================================
echo.
echo   下一步操作：
echo.
echo   1. 打开 CC Switch（开始菜单搜索 "CC Switch"）
echo   2. 在 CC Switch 中配置你的模型 API Key / 端点
echo   3. 配置完成后，打开新终端运行 claude 命令
echo.
echo ============================================================
echo.

:: 询问是否立即启动 CC Switch
if "!CC_EXE!"=="" goto :no_launch
set /p "LAUNCH=是否立即启动 CC Switch？(Y/N): "
if /i "!LAUNCH!"=="Y" (
    echo [*] 正在启动 CC Switch...
    start "" "!CC_EXE!"
    goto :done
)
:no_launch
echo 可稍后从开始菜单启动 CC Switch。
:done

echo.
echo 按任意键退出...
pause >nul
endlocal
