# Moltbot 快速启动指南

## 当前状态
- ✅ Moltbot 已通过 npm 全局安装 (`moltbot@0.1.0`)
- ⚠️  Node.js 版本警告：需要 >=24，当前是 v22.22.0
- ⚠️  可执行文件可能未正确链接

## 解决方案

### 方案 1: 从源码构建（推荐）

如果全局安装的包不完整，可以从源码构建：

```bash
# 1. 克隆项目（在用户目录）
cd ~
git clone https://github.com/moltbot/moltbot.git moltbot-src
cd moltbot-src

# 2. 安装 pnpm（如果还没有）
npm install -g pnpm

# 3. 安装依赖
pnpm install

# 4. 构建 UI
pnpm ui:build

# 5. 构建项目
pnpm build

# 6. 使用本地构建的版本
pnpm moltbot onboard --install-daemon
pnpm moltbot gateway --port 18789 --verbose
```

### 方案 2: 直接使用 node 运行

如果全局安装的包存在，可以尝试直接运行：

```bash
# 查找可执行文件
node /usr/local/lib/node_modules/moltbot/dist/index.js --help

# 或者创建别名
alias moltbot='node /usr/local/lib/node_modules/moltbot/dist/index.js'
```

### 方案 3: 升级 Node.js 到 24（最佳方案）

1. **下载 Node.js 24 安装包：**
   - 淘宝镜像：https://npmmirror.com/mirrors/node/v24.11.0/node-v24.11.0.pkg
   - 官方：https://nodejs.org/dist/v24.11.0/node-v24.11.0.pkg

2. **安装后重新安装 moltbot：**
   ```bash
   sudo npm install -g moltbot@latest
   ```

3. **运行初始化：**
   ```bash
   moltbot onboard --install-daemon
   ```

## 初始化配置

运行 `moltbot onboard --install-daemon` 后，需要配置：

1. **模型选择**
   - 推荐：Anthropic Pro/Max (100/200) + Opus 4.5
   - 需要设置 API 密钥或 OAuth

2. **通道配置**
   - WhatsApp、Telegram、Slack、Discord 等
   - 每个通道需要相应的认证

3. **守护进程安装**
   - macOS: launchd 服务
   - Linux: systemd 用户服务

## 启动 Gateway

```bash
# 开发模式（详细日志）
moltbot gateway --port 18789 --verbose

# 生产模式
moltbot gateway --port 18789
```

## 访问控制界面

Gateway 启动后访问：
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

# 查看节点
moltbot nodes list
```

## 配置文件位置

- 主配置: `~/.clawdbot/moltbot.json`
- 工作空间: `~/clawd/` (默认)
- 凭证: `~/.clawdbot/credentials/`

## 故障排除

1. **如果命令找不到：**
   ```bash
   # 检查安装位置
   npm list -g moltbot
   npm root -g

   # 检查 PATH
   echo $PATH
   ```

2. **如果版本不匹配：**
   - 升级到 Node.js 24
   - 或从源码构建（可能兼容 Node.js 22）

3. **查看详细日志：**
   ```bash
   moltbot gateway --port 18789 --verbose
   ```

## 下一步

完成部署后，参考：
- 官方文档: https://docs.molt.bot
- 快速开始: https://docs.molt.bot/getting-started
- GitHub: https://github.com/moltbot/moltbot
