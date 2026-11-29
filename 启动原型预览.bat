@echo off
chcp 65001 >nul
echo 正在启动 FluxDrop 闪存舱 1:1 iPhone 交互原型...
start "" "http://127.0.0.1:5173"
node "%~dp0prototype\serve.mjs"
pause
