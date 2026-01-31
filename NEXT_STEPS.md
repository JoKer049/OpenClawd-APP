# Moltbot 部署 - 下一步操作

## ✅ 当前状态

- ✅ Moltbot 已成功安装 (`2026.1.27-beta.1`)
- ✅ 命令可用：`moltbot --version` 正常工作
- ⏳ 等待完成初始化向导

## 🚀 需要手动完成的步骤

### 1. 完成初始化向导

初始化向导已经启动，你需要：

1. **阅读安全警告** - 了解 Moltbot 的安全注意事项
2. **选择 "Yes"** - 确认继续
3. **按照向导提示完成配置**：
   - Gateway 配置
   - 工作空间设置
   - 模型选择（推荐 Anthropic Pro/Max + Opus 4.5）
   - 通道配置（WhatsApp、Telegram、Slack 等）
   - 守护进程安装

### 2. 启动 Gateway

初始化完成后，启动 Gateway：

```bash
# 开发模式（详细日志）
moltbot gateway --port 18789 --verbose

# 或者如果已安装守护进程，它会自动运行
```

### 3. 访问控制界面

Gateway 启动后，访问：
- **控制界面**: http://127.0.0.1:18789
- **WebSocket**: ws://127.0.0.1:18789

## 📝 常用命令

```bash
# 检查系统状态
moltbot doctor

# 发送消息
moltbot message send --to +1234567890 --message "Hello"

# 与助手对话
moltbot agent --message "Ship checklist" --thinking high

# 查看配置
moltbot config get

# 打开控制面板
moltbot dashboard
```

## 🔧 如果向导中断

如果初始化向导被中断，可以重新运行：

```bash
moltbot onboard --install-daemon
```

或者使用基础设置：

```bash
moltbot setup
```

## 📍 配置文件位置

- **主配置**: `~/.clawdbot/moltbot.json`
- **工作空间**: `~/clawd/` (默认)
- **凭证**: `~/.clawdbot/credentials/`

## 🔗 参考文档

- 官方文档: https://docs.molt.bot
- 快速开始: https://docs.molt.bot/getting-started
- 安全指南: https://docs.molt.bot/gateway/security

## ⚠️ 注意事项

1. **Node.js 版本**: 虽然当前是 v22.22.0，但 Moltbot 推荐 >=24。如果遇到问题，建议升级。
2. **安全配置**: 确保正确配置了配对/白名单和工具权限
3. **模型认证**: 需要设置 API 密钥或 OAuth 才能使用 AI 功能
