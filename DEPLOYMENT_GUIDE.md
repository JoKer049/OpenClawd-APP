# Moltbot 部署指南

## 当前状态
- ✅ Node.js v22.22.0 已安装（满足要求 ≥22）
- ⚠️  npm 网络连接问题（无法访问 registry.npmjs.org）
- ⚠️  项目目录权限问题

## 解决方案

### 方案 1: 配置 npm 镜像（推荐）

如果在中国大陆，可以使用淘宝镜像：

```bash
# 设置 npm 镜像
npm config set registry https://registry.npmmirror.com

# 或者使用 cnpm
npm install -g cnpm --registry=https://registry.npmmirror.com
cnpm install -g moltbot@latest
```

### 方案 2: 从源码构建

1. **克隆项目**（如果网络允许）:
```bash
cd ~/Code
git clone https://github.com/moltbot/moltbot.git
cd moltbot
```

2. **安装依赖**:
```bash
# 安装 pnpm（如果还没有）
npm install -g pnpm --registry=https://registry.npmmirror.com

# 安装项目依赖
pnpm install
```

3. **构建项目**:
```bash
pnpm ui:build  # 首次运行会自动安装 UI 依赖
pnpm build
```

4. **运行初始化**:
```bash
pnpm moltbot onboard --install-daemon
```

5. **启动 Gateway**:
```bash
pnpm gateway:watch  # 开发模式（自动重载）
# 或
pnpm moltbot gateway --port 18789 --verbose
```

### 方案 3: 使用代理

如果有代理服务器：

```bash
npm config set proxy http://your-proxy:port
npm config set https-proxy http://your-proxy:port
npm install -g moltbot@latest
```

## 初始化配置

运行初始化向导后，需要配置：

1. **模型选择**: 推荐 Anthropic Pro/Max (100/200) + Opus 4.5
2. **认证**: 设置 OAuth 或 API 密钥
3. **通道配置**: 配置 WhatsApp、Telegram、Slack 等
4. **守护进程**: 安装 launchd (macOS) 或 systemd (Linux) 服务

## 启动服务

### 开发模式
```bash
moltbot gateway --port 18789 --verbose
```

### 生产模式（守护进程）
```bash
# 如果已安装守护进程
launchctl list | grep moltbot  # macOS 检查服务状态

# 手动启动
moltbot gateway --port 18789
```

## 访问控制界面

Gateway 启动后，访问：
- 控制界面: http://127.0.0.1:18789
- WebSocket: ws://127.0.0.1:18789

## 常用命令

```bash
# 检查系统状态
moltbot doctor

# 发送消息
moltbot message send --to +1234567890 --message "Hello"

# 与助手对话
moltbot agent --message "Ship checklist" --thinking high

# 更新到最新版本
moltbot update --channel stable
```

## 配置文件位置

- 主配置: `~/.clawdbot/moltbot.json`
- 工作空间: `~/clawd/` (默认)
- 凭证: `~/.clawdbot/credentials/`

## 故障排除

1. **检查 Node.js 版本**: `node -v` (需要 ≥22)
2. **检查网络连接**: `ping registry.npmjs.org`
3. **检查权限**: 确保有写入 `~/.clawdbot` 的权限
4. **查看日志**: Gateway 启动时会显示详细日志

## 下一步

完成部署后，参考官方文档：
- 完整文档: https://docs.molt.bot
- 快速开始: https://docs.molt.bot/getting-started
- 配置参考: https://docs.molt.bot/config
