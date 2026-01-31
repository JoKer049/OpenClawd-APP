#!/bin/bash
# Alfred 5 卸载脚本
# 需要管理员权限

set -e

echo "正在卸载 Alfred 5..."
echo ""

# 退出 Alfred 5（如果正在运行）
echo "1. 退出 Alfred 5 应用程序..."
osascript -e 'quit app "Alfred 5"' 2>/dev/null || echo "   Alfred 5 未运行或已退出"
sleep 2

# 删除应用程序
echo "2. 删除应用程序..."
sudo rm -rf "/Applications/Alfred 5.app" && echo "   ✓ 应用程序已删除" || echo "   ✗ 删除应用程序失败"

# 删除应用支持文件
echo "3. 删除应用支持文件..."
sudo rm -rf ~/Library/Application\ Support/Alfred && echo "   ✓ 应用支持文件已删除" || echo "   ✗ 删除应用支持文件失败"

# 删除偏好设置
echo "4. 删除偏好设置..."
sudo rm -f ~/Library/Preferences/com.runningwithcrayons.Alfred*.plist && echo "   ✓ 偏好设置已删除" || echo "   ✗ 删除偏好设置失败"

# 删除缓存
echo "5. 删除缓存文件..."
sudo rm -rf ~/Library/Caches/com.runningwithcrayons.Alfred && echo "   ✓ 缓存文件已删除" || echo "   ✗ 删除缓存文件失败"

# 检查 LaunchAgents
echo "6. 检查启动项..."
if [ -d ~/Library/LaunchAgents ]; then
    sudo rm -f ~/Library/LaunchAgents/*alfred* 2>/dev/null && echo "   ✓ 启动项已删除" || echo "   (未找到启动项)"
else
    echo "   (未找到 LaunchAgents 目录)"
fi

echo ""
echo "卸载完成！"
echo ""
echo "如果某些文件无法删除，请手动检查以下位置："
echo "  - /Applications/Alfred 5.app"
echo "  - ~/Library/Application Support/Alfred"
echo "  - ~/Library/Preferences/com.runningwithcrayons.Alfred*.plist"
echo "  - ~/Library/Caches/com.runningwithcrayons.Alfred"
