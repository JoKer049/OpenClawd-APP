# 安装 ffmpeg 与 camsnap

## 1. 安装 ffmpeg

在 macOS 上使用 Homebrew 安装：

```bash
brew install ffmpeg
# 安装可能需数分钟，请在本机终端中执行并等待完成
```

若曾出现「Another active Homebrew update」或「frei0r-plugins SHA256 mismatch」，可先清理再安装（**一次性执行**）：

```bash
# 解除 Homebrew 锁 + 删除损坏的 frei0r 缓存
rm -f /usr/local/var/homebrew/locks/update
rm -f "$HOME/Library/Caches/Homebrew/downloads/049df6680300f84c3832e7dfad6cf3179799529f22e3d09ae127674128e334ce--frei0r-plugins-1.6.1.tar.gz"
brew install ffmpeg
```

安装完成后验证：

```bash
ffmpeg -version
```

## 2. 安装 Go（camsnap 的依赖）

camsnap 需要 **Go 1.25+**。如果尚未安装 Go：

**方式 A：使用 Homebrew 安装（推荐）**
```bash
brew install go
```

**方式 B：从官网下载安装包**
1. 访问 https://go.dev/dl/
2. 下载 macOS 安装包（.pkg）
3. 双击安装
4. 验证：`go version`

## 3. 安装 camsnap

常用的是 [steipete/camsnap](https://github.com/steipete/camsnap)，用于从 RTSP/ONVIF 摄像头抓图、短视频和运动检测。依赖 **Go 1.25+** 和 **ffmpeg**。

### 方式 A：用 Go 直接安装（推荐）

```bash
go install github.com/steipete/camsnap/cmd/camsnap@latest
```

安装后二进制一般在 `$GOPATH/bin` 或 `$HOME/go/bin`。如果 `camsnap` 命令找不到，需要将该目录加入 `PATH`：

```bash
# 在 ~/.zshrc 中添加（如果使用 bash，则添加到 ~/.bash_profile）
echo 'export PATH="$HOME/go/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

### 方式 B：克隆源码后编译

```bash
git clone https://github.com/steipete/camsnap.git
cd camsnap
go build -o camsnap ./cmd/camsnap
# 可将 camsnap 移到 PATH 目录，例如：
# sudo mv camsnap /usr/local/bin/
```

验证：

```bash
camsnap --help
```

## 故障排除

- **Homebrew 提示有另一个更新进程在运行**：关闭其他终端里的 `brew update`/`brew install`，或删除锁文件后再试（见上面注释）。
- **SHA256 mismatch（如 frei0r-plugins）**：缓存损坏或上游文件已变（formula 期望的校验和与当前下载不一致）。先按上面「清理再安装」一次性执行锁+缓存删除后重试。若**删除缓存后仍反复出现同一 SHA256 错误**，说明上游已更新、当前 Homebrew formula 过旧，建议改用 **ffmpeg 静态构建** 跳过 brew 编译：
  1. 打开 [evermeet.cx/ffmpeg](https://evermeet.cx/ffmpeg/)，下载与系统架构匹配的 zip（如 Apple Silicon 选 ffmpeg、ffprobe、ffplay 的 arm64 版）。
  2. 解压后将 `ffmpeg`、`ffprobe` 等可执行文件放到 PATH 目录（如 `/usr/local/bin` 或 `$HOME/bin`）。
  3. 终端执行 `ffmpeg -version` 验证。
- **macOS 26.x 预发布版本**：Homebrew 可能提示不支持，部分 formula 会编译失败，可直接用 [ffmpeg 静态构建](https://evermeet.cx/ffmpeg/) 免编译安装。
- **camsnap 找不到**：把 `$HOME/go/bin` 加入 `PATH`，例如在 `~/.zshrc` 中加：`export PATH="$HOME/go/bin:$PATH"`，然后执行 `source ~/.zshrc`。
