# Go 语言安装指南

## 🔍 当前状态

- ✅ 系统: macOS (ARM64)
- ❌ Go 未安装
- ⚠️ 网络问题: 环境变量配置了代理 `http://127.0.0.1:7897`，但代理服务未运行

## 📥 安装方法

### 方法 1: 使用官方安装包（推荐）

#### 步骤 1: 临时禁用代理下载

由于环境变量设置了代理但服务未运行，需要临时禁用代理：

```bash
# 临时取消代理环境变量并下载
cd /tmp
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy \
  curl --noproxy "*" -L -o go_installer.pkg \
  "https://go.dev/dl/go1.25.6.darwin-arm64.pkg"

# 如果直接下载失败，可以尝试使用国内镜像
curl -L -o go_installer.pkg \
  "https://goproxy.cn/dl/go1.25.6.darwin-arm64.pkg"
```

#### 步骤 2: 安装

```bash
# 使用命令行安装
sudo installer -pkg /tmp/go_installer.pkg -target /

# 或者双击安装包进行图形化安装
open /tmp/go_installer.pkg
```

#### 步骤 3: 验证安装

```bash
# 检查 Go 版本
go version

# 应该显示: go version go1.25.6 darwin/arm64
```

#### 步骤 4: 配置环境变量（可选）

编辑 `~/.zshrc` 文件：

```bash
# 添加以下内容
export PATH=$PATH:/usr/local/go/bin
export GOPATH=$HOME/go
export PATH=$PATH:$GOPATH/bin
```

然后重新加载配置：

```bash
source ~/.zshrc
```

### 方法 2: 使用 Homebrew（如果代理问题解决）

```bash
# 等待 Homebrew 更新完成
# 然后安装
brew install go

# 验证
go version
```

**注意**: 当前 Homebrew 有权限问题，需要先修复：

```bash
sudo chown -R $(whoami) /usr/local/Cellar
```

### 方法 3: 手动下载安装

1. **访问下载页面**:
   - 官方: https://go.dev/dl/
   - 国内镜像: https://goproxy.cn/dl/

2. **下载 macOS ARM64 版本**:
   - 文件名: `go1.25.6.darwin-arm64.pkg`
   - 大小: 约 56MB

3. **双击安装包**进行安装

4. **验证安装**:
   ```bash
   go version
   ```

## 🔧 解决网络/代理问题

### 选项 A: 启动代理服务

如果您有代理软件（如 Clash、V2Ray 等），请启动它：

```bash
# 检查代理服务是否运行
lsof -i :7897

# 如果未运行，启动您的代理软件
```

### 选项 B: 临时禁用代理

在下载时临时禁用代理：

```bash
# 方法1: 使用 env 命令
env -u HTTP_PROXY -u HTTPS_PROXY -u http_proxy -u https_proxy curl ...

# 方法2: 使用 --noproxy 选项
curl --noproxy "*" ...

# 方法3: 临时取消环境变量
unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy
curl ...
```

### 选项 C: 配置正确的代理

如果代理服务在其他端口运行，更新环境变量：

```bash
# 检查可用的代理端口
lsof -i -P | grep LISTEN | grep -E ":(7890|7891|1080|1087)"

# 如果代理在 1087 端口（privoxy），可以临时设置:
export HTTP_PROXY=http://127.0.0.1:1087
export HTTPS_PROXY=http://127.0.0.1:1087
```

## ✅ 安装后验证

```bash
# 1. 检查版本
go version

# 2. 检查环境变量
go env

# 3. 创建测试程序
mkdir -p ~/go/src/hello
cd ~/go/src/hello
cat > main.go << 'EOF'
package main

import "fmt"

func main() {
    fmt.Println("Hello, Go!")
}
EOF

# 4. 运行测试
go run main.go
```

## 📚 下一步

安装完成后，您可以：

1. **设置 Go 模块代理**（如果在中国大陆）:
   ```bash
   go env -w GOPROXY=https://goproxy.cn,direct
   go env -w GOSUMDB=sum.golang.google.cn
   ```

2. **学习 Go 语言**:
   - 官方教程: https://go.dev/doc/tutorial/
   - 中文教程: https://golang.google.cn/doc/

3. **安装常用工具**:
   ```bash
   go install golang.org/x/tools/gopls@latest
   ```

## 🆘 遇到问题？

如果安装过程中遇到问题：

1. 检查网络连接
2. 确认代理配置正确
3. 查看错误日志
4. 尝试使用不同的安装方法
