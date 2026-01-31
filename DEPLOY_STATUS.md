# Moltbot 部署状态总结

## 📊 当前状态

### ✅ 已完成
- Node.js v22.22.0 已安装（满足最低要求，但推荐 >=24）
- Moltbot 包已通过 npm 全局安装 (`moltbot@0.1.0`)

### ⚠️ 问题
1. **全局安装的包不完整**：只是一个占位符，不是真正的可执行文件
2. **Node.js 版本警告**：推荐 >=24，当前是 v22.22.0
3. **权限问题**：无法在当前目录克隆项目

## 🚀 推荐解决方案

### 方案 1: 从源码构建（最佳）

由于全局安装的包不完整，需要从源码构建：

```bash
# 1. 选择一个有写权限的目录（如 ~/Downloads 或 /tmp）
cd ~/Downloads  # 或 cd /tmp

# 2. 克隆项目
git clone https://github.com/moltbot/moltbot.git
cd moltbot

# 3. 安装 pnpm（如果还没有）
npm install -g pnpm

# 4. 安装依赖
pnpm install

# 5. 构建 UI（首次运行会自动安装 UI 依赖）
pnpm ui:build

# 6. 构建项目
pnpm build

# 7. 运行初始化向导
pnpm moltbot onboard --install-daemon

# 8. 启动 Gateway
pnpm moltbot gateway --port 18789 --verbose
```

### 方案 2: 升级 Node.js 后重新安装

1. **下载并安装 Node.js 24：**
   - 淘宝镜像：https://npmmirror.com/mirrors/node/v24.11.0/node-v24.11.0.pkg
   - 下载后双击安装

2. **重新安装 moltbot：**
   ```bash
   sudo npm install -g moltbot@latest
   ```

3. **验证安装：**
   ```bash
   moltbot --version
   moltbot --help
   ```

4. **运行初始化：**
   ```bash
   moltbot onboard --install-daemon
   moltbot gateway --port 18789 --verbose
   ```

## 📝 初始化配置步骤

运行 `moltbot onboard --install-daemon` 后，需要配置：

### 1. 模型选择
- **推荐**：Anthropic Pro/Max (100/200) + Opus 4.5
- 需要设置 API 密钥或 OAuth 认证

### 2. 通道配置
- **WhatsApp**: 需要链接设备 (`moltbot channels login`)
- **Telegram**: 需要 Bot Token
- **Slack**: 需要 Bot Token 和 App Token
- **Discord**: 需要 Bot Token
- 其他通道按需配置

### 3. 守护进程
- macOS: 会自动安装 launchd 服务
- 服务会在后台运行，开机自启

## 🎯 快速启动命令

```bash
# 检查系统状态
moltbot doctor

# 启动 Gateway（开发模式）
moltbot gateway --port 18789 --verbose

# 发送消息
moltbot message send --to +1234567890 --message "Hello"

# 与助手对话
moltbot agent --message "Ship checklist" --thinking high
```

## 📍 重要路径

- **配置文件**: `~/.clawdbot/moltbot.json`
- **工作空间**: `~/clawd/` (默认)
- **凭证存储**: `~/.clawdbot/credentials/`
- **Gateway 地址**: http://127.0.0.1:18789

## 🔗 参考文档

- 官方文档: https://docs.molt.bot
- 快速开始: https://docs.molt.bot/getting-started
- GitHub: https://github.com/moltbot/moltbot
- 配置参考: https://docs.molt.bot/config

## 💡 提示

1. **如果遇到权限问题**，尝试在其他目录（如 `~/Downloads` 或 `/tmp`）克隆项目
2. **网络问题**可以使用代理或镜像
3. **Node.js 版本**虽然当前是 v22，但可能可以运行，建议升级到 v24 以获得最佳体验
