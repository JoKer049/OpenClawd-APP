#!/bin/bash
# Moltbot 启动脚本

set -e

echo "🦞 Moltbot 启动脚本"
echo ""

# 检查 Node.js 版本
NODE_VERSION=$(node -v | cut -d'v' -f2 | cut -d'.' -f1)
echo "当前 Node.js 版本: $(node -v)"
if [ "$NODE_VERSION" -lt 24 ]; then
    echo "⚠️  警告: Moltbot 推荐 Node.js >= 24，当前版本可能不完全兼容"
    echo "   建议升级到 Node.js 24: https://npmmirror.com/mirrors/node/v24.11.0/"
    echo ""
    read -p "是否继续？(y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# 查找 moltbot
MOLTBOT_PATH="/usr/local/lib/node_modules/moltbot/dist/index.js"

if [ ! -f "$MOLTBOT_PATH" ]; then
    echo "❌ 错误: 找不到 moltbot 安装文件"
    echo "   请运行: sudo npm install -g moltbot@latest"
    exit 1
fi

echo "✅ 找到 moltbot: $MOLTBOT_PATH"
echo ""

# 检查命令
COMMAND=${1:-"help"}

case "$COMMAND" in
    onboard)
        echo "🚀 运行初始化向导..."
        node "$MOLTBOT_PATH" onboard --install-daemon
        ;;
    gateway)
        PORT=${2:-"18789"}
        echo "🚀 启动 Gateway (端口: $PORT)..."
        node "$MOLTBOT_PATH" gateway --port "$PORT" --verbose
        ;;
    doctor)
        echo "🔍 检查系统状态..."
        node "$MOLTBOT_PATH" doctor
        ;;
    *)
        echo "用法: $0 [command] [options]"
        echo ""
        echo "命令:"
        echo "  onboard          - 运行初始化向导并安装守护进程"
        echo "  gateway [port]   - 启动 Gateway (默认端口: 18789)"
        echo "  doctor           - 检查系统状态"
        echo ""
        echo "示例:"
        echo "  $0 onboard"
        echo "  $0 gateway 18789"
        echo "  $0 doctor"
        echo ""
        echo "或者直接运行:"
        echo "  node $MOLTBOT_PATH [command]"
        ;;
esac
