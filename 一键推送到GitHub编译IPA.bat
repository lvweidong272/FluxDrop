@echo off
chcp 65001 >nul
cd /d "%~dp0"

echo ========================================================
echo   闪存舱 · FluxDrop (by KevinStudio)
echo   一键推送更新到 GitHub 自动云编译原生 iOS 安装包 (.ipa)
echo ========================================================
echo.

for /f "delims=" %%i in ('git remote get-url origin 2^>nul') do set EXISTING_URL=%%i

if not "%EXISTING_URL%"=="" (
  echo 已检测到绑定的 GitHub 仓库：%EXISTING_URL%
  set REPO_URL=%EXISTING_URL%
) else (
  set /p REPO_URL=请粘贴你的 GitHub 仓库地址 (例如 https://github.com/你的用户名/FluxDrop.git): 
  if "%REPO_URL%"=="" (
    echo 未输入仓库地址，已取消。
    pause
    exit /b 1
  )
  git remote add origin "%REPO_URL%"
)

git add .
git diff --cached --quiet || git commit -m "Fix SwiftUI compiler types for Xcode 16.4 Release IPA"
git branch -M main
echo.
echo 正在推送最新修复代码到 GitHub...
git push -u origin main

if %ERRORLEVEL% EQU 0 (
  echo.
  echo ========================================================
  echo [推送成功！]
  echo 请打开 https://github.com/lvweidong272/FluxDrop/actions
  echo 等待 2~3 分钟绿色对勾完成后，点进去在最底部 Artifacts 下载
  echo [FluxDrop-iOS-Unsigned-IPA] 解压即可获得 FluxDrop.ipa！
  echo ========================================================
) else (
  echo.
  echo [推送遇到问题] 请检查网络是否可访问 GitHub。
)
echo.
pause
