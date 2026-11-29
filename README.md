# 闪存舱 · FluxDrop

> **by KevinStudio** · 等待上架 iOS，后续会适配 Android、HarmonyOS  
> 专治「把微信文件传输助手当备忘录、结果越存越乱」的个人极简闪存舱。支持随手输入自动归类、默认 7 天保质期自动清淤、重要内容永久保存、丝滑手势管理与浅色 / 暗夜流光双主题。

---

## 目录结构

- `prototype/standalone.html` — **零依赖全功能单文件版**（支持桌面 1:1 交互预览，也支持在 iPhone Safari 中「添加到主屏幕」作为全屏独立 Web App 使用）
- `prototype/serve.mjs` — 本地 / 局域网预览服务（同时支持电脑 `127.0.0.1:5173` 与同一 Wi-Fi 下手机直连）
- `ios/` — **完整原生 SwiftUI (iOS 17+) 工程**（基于 XcodeGen `project.yml`）
- `.github/workflows/build-ios-ipa.yml` — **GitHub Actions 免费云端 macOS 编译打包 `FluxDrop.ipa`**

---

## 如何在你的 iPhone 上立即用上「闪存舱 · FluxDrop」？（两种方案）

### 方案一：30 秒免编译立即上手（全屏主屏幕 PWA 版 · 零门槛）

`standalone.html` 已内置 iOS 全屏安全区（灵动岛 / 底部横条自适应）与本地持久化存储，无需编译即可直接装到 iPhone 桌面：

1. **同一 Wi-Fi 局域网直连**（或将 `prototype/standalone.html` 改名为 `index.html` 托管到免费的 GitHub Pages / Cloudflare Pages 实现永久离线可用）：
   - 在电脑双击运行 `启动原型预览.bat`（或运行 `node prototype/serve.mjs`），控制台会打印出 `iPhone LAN Access: http://192.168.x.x:5173`（需确保电脑防火墙允许 Node 局域网访问）。
2. 用 iPhone 自带的 **Safari 浏览器** 打开该地址。
3. 点击 Safari 底部中间的 **「分享」按钮（方框向上箭头）** → 下滑选择 **「添加到主屏幕」** → 点击右上角 **「添加」**。
4. 从 iPhone 桌面点击 **「闪存舱」** 图标打开，即可以 **无地址栏的 100% 原生全屏形态** 日常使用！

---

### 方案二：安装 100% 纯原生 SwiftUI `.ipa` 独立应用（Windows 免费云编译 + 自签）

不需要购买 Mac，也不需要 \$99/年的苹果开发者账号，用 GitHub 免费云端 macOS 编译出 `.ipa` 后自签安装：

#### 第 1 步：用 GitHub Actions 免费云端编译 `FluxDrop.ipa`
1. 登录 GitHub 新建一个仓库（例如 `FluxDrop`，公开仓库完全免费无限制）。
2. 在电脑终端进入 `E:\GMN\FluxDrop`，将代码推送到 GitHub：
   ```powershell
   cd E:\GMN\FluxDrop
   git init
   git add .
   git commit -m "FluxDrop by KevinStudio"
   git branch -M main
   git remote add origin https://github.com/<你的GitHub用户名>/FluxDrop.git
   git push -u origin main
   ```
3. 打开 GitHub 仓库顶部的 **Actions** 标签页，会看到 **Build Unsigned iOS IPA** 正在自动运行（也可手动点 `Run workflow`）。
4. 等待约 **2～3 分钟** 编译完成后，点进该次构建，在页面最底部 **Artifacts** 下载 `FluxDrop-iOS-Unsigned-IPA`，解压即可得到 **`FluxDrop.ipa`**。

#### 第 2 步：在 Windows 上用普通 Apple ID 免费签名装进 iPhone（二选一）

- **方式 A：Sideloadly（最简单，3 分钟装好）**
  1. 在电脑安装 [Sideloadly](https://sideloadly.io/) 以及苹果官网版 **iTunes** 和 **iCloud**（注意不要装微软商店版）。
  2. 用数据线将 iPhone 连接电脑（手机上点「信任此电脑」），打开 Sideloadly，把 `FluxDrop.ipa` 拖入窗口。
  3. 输入你的普通 Apple ID 账号，点击 **Start**，等待安装完成。
  4. 首次安装需在 iPhone 上完成两步授权：
     - **设置 → 通用 → VPN 与设备管理** → 点击你的 Apple ID 开发者应用 → 点击 **「信任」**。
     - **设置 → 隐私与安全性 → 滑到最底部开启「开发者模式」**（重启手机确认一次即可）。
  5. 免费个人签名的有效期为 **7 天**；到期前或到期后只需连线再点一次 Start 覆盖重签，**里面存的所有闪存内容与文件都会完整保留，不会丢失**。

- **方式 B：SideStore（强烈推荐 · 手机端 Wi-Fi 自动续签，告别插电脑）**
  1. 按 [SideStore 官网指引](https://sidestore.io/) 在 Windows 上首次配对安装好 SideStore。
  2. 把下载好的 `FluxDrop.ipa` 发送到 iPhone「文件」App，在手机打开 **SideStore → My Apps → 右上角 `+`** 选择 `FluxDrop.ipa` 即可安装。
  3. 之后只要手机连着 Wi-Fi 打开配套 WireGuard 通道，在 SideStore 点一下 **Refresh All** 就能直接在手机上续满 7 天，再也不用插电脑！
