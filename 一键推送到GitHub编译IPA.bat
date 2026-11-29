@echo off
chcp 65001 >nul
cd /d "%~dp0"

echo ========================================================
echo   闪存舱 · FluxDrop (by KevinStudio)
echo   一键推送到 GitHub 自动云编译原生 iOS 安装包 (.ipa)
echo ========================================================
echo.
echo 请先在浏览器打开 https://github.com/new 新建一个仓库：
echo   1. Repository name 填：FluxDrop
echo   2. 选择 Public（公开仓库免费无限编译）
echo   3. 不要勾选 Add a README file，直接点 Create repository
echo.
set /p REPO_URL=请粘贴你的 GitHub 仓库地址 (例如 https://github.com/你的用户名/FluxDrop.git): 

if "%REPO_URL%"=="" (
  echo 未输入仓库地址，已取消。
  pause
  exit /b 1
)

git add .
git diff --cached --quiet || git commit -m "Update FluxDrop by KevinStudio"
git branch -M main
git remote remove origin 2>nul
git remote add origin "%REPO_URL%"
echo.
echo 正在推送到 GitHub（若弹出 GitHub 登录窗口，请在浏览器点击授权）...
git push -u origin main

if %ERRORLEVEL% EQU 0 (
  echo.
  echo ========================================================
  echo [推送成功！]
  echo 请打开你的 GitHub 仓库页面，点击顶部的 [Actions] 标签页，
  echo 等待 2~3 分钟绿色勾号完成后，在页面最底部 Artifacts 下载
  echo [FluxDrop-iOS-Unsigned-IPA] 解压即可获得 FluxDrop.ipa！
  echo ========================================================
) else (
  echo.
  echo [推送遇到问题] 请检查仓库地址是否正确或网络是否可访问 GitHub。
)
echo.
pause
