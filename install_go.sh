#!/bin/bash
# Go 语言安装脚本

set -e

echo "🚀 开始安装 Go 语言..."

# 检查是否已安装
if command -v go &> /dev/null; then
    echo "✅ Go 已安装: $(go version)"
    exit 0
fi

# 设置变量
GO_VERSION="1.25.6"
ARCH="arm64"
OS="darwin"
INSTALL_DIR="/usr/local"
DOWNLOAD_URL="https://go.dev/dl/go${GO_VERSION}.${OS}-${ARCH}.pkg"
TEMP_DIR="/tmp"
INSTALLER="${TEMP_DIR}/go_installer.pkg"

echo "📦 准备下载 Go ${GO_VERSION} for macOS ${ARCH}..."

# 方法1: 尝试直接下载（如果网络允许）
echo "尝试方法1: 直接下载..."
if curl --connect-timeout 10 -L -o "${INSTALLER}" "${DOWNLOAD_URL}" 2>/dev/null; then
    echo "✅ 下载成功"
    echo "📥 安装包已下载到: ${INSTALLER}"
    echo ""
    echo "请运行以下命令完成安装:"
    echo "  sudo installer -pkg ${INSTALLER} -target /"
    echo ""
    echo "或者双击安装包文件进行图形化安装"
    exit 0
fi

# 方法2: 使用代理下载（如果配置了代理）
if [ -n "$HTTP_PROXY" ] || [ -n "$http_proxy" ]; then
    PROXY="${HTTP_PROXY:-$http_proxy}"
    echo "尝试方法2: 使用代理 ${PROXY} 下载..."
    if curl -x "${PROXY}" --connect-timeout 10 -L -o "${INSTALLER}" "${DOWNLOAD_URL}" 2>/dev/null; then
        echo "✅ 下载成功（通过代理）"
        echo "📥 安装包已下载到: ${INSTALLER}"
        echo ""
        echo "请运行以下命令完成安装:"
        echo "  sudo installer -pkg ${INSTALLER} -target /"
        exit 0
    fi
fi

# 如果都失败了，提供手动安装指南
echo "❌ 自动下载失败"
echo ""
echo "📋 请手动安装 Go:"
echo ""
echo "1. 访问 Go 官网下载页面:"
echo "   https://go.dev/dl/"
echo ""
echo "2. 下载 macOS ARM64 版本:"
echo "   go${GO_VERSION}.${OS}-${ARCH}.pkg"
echo ""
echo "3. 双击下载的 .pkg 文件进行安装"
echo ""
echo "4. 安装完成后，验证安装:"
echo "   go version"
echo ""
echo "5. 配置环境变量（如果需要）:"
echo "   在 ~/.zshrc 或 ~/.bash_profile 中添加:"
echo "   export PATH=\$PATH:/usr/local/go/bin"
echo "   export GOPATH=\$HOME/go"
echo "   export PATH=\$PATH:\$GOPATH/bin"
