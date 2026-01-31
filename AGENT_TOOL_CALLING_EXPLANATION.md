# 为什么需要通过子Agent调用工具？

## 📋 问题分析

根据你提供的截图和Moltbot文档，主Agent**理论上应该可以直接调用工具**（如`web_search`），但实际使用中却需要通过子Agent才能成功。这可能有以下几个原因：

## 🔍 可能的原因

### 1. **工具调用失败后的回退机制**
   - 主Agent尝试直接调用`web_search`时遇到问题（网络错误、API限制、超时等）
   - 系统自动回退到使用子Agent作为备选方案
   - 子Agent可能在不同的执行环境中运行，具有更好的容错能力

### 2. **工具权限配置问题**
   虽然你的配置文件中`web.search`已启用，但可能存在：
   - 主Agent的工具策略限制
   - 某些工具被配置为仅子Agent可用
   - 沙箱环境限制

### 3. **架构设计（隔离执行）**
   根据Moltbot文档，子Agent的设计目的包括：
   - **并行化长时间任务**：不阻塞主Agent
   - **隔离执行环境**：独立的session和上下文
   - **故障隔离**：子Agent失败不影响主Agent

### 4. **工具可用性差异**
   子Agent默认获得**除Session工具外的所有工具**，可能在某些情况下：
   - 子Agent有更完整的工具访问权限
   - 子Agent运行在不同的执行上下文中
   - 子Agent有更好的错误处理机制

## ✅ 解决方案

### 方案1: 检查工具配置

检查主Agent是否有工具权限限制：

```bash
# 查看当前配置
moltbot config get

# 检查工具配置部分
cat ~/.clawdbot/moltbot.json | jq '.tools'
```

确保主Agent可以访问所需工具，配置示例：

```json
{
  "tools": {
    "web": {
      "search": {
        "enabled": true,
        "apiKey": "your-api-key",
        "provider": "brave"
      }
    }
  },
  "agents": {
    "defaults": {
      "tools": {
        // 确保主Agent可以访问web工具
        "allow": ["web_search", "web_fetch"]
      }
    }
  }
}
```

### 方案2: 检查网络和API配置

如果`web_search`直接调用失败，检查：

1. **网络连接**：
   ```bash
   # 测试网络连接
   curl -I https://api.search.brave.com
   ```

2. **API密钥有效性**：
   - 确认Brave Search API密钥有效
   - 检查API配额和限制

3. **代理配置**：
   你的配置中有Telegram代理，可能需要为web工具也配置代理：
   ```json
   {
     "tools": {
       "web": {
         "search": {
           "enabled": true,
           "apiKey": "BSAth1PoITsN-Vfy6CGh7pHXvLMmVqu",
           "provider": "brave",
           "proxy": "http://127.0.0.1:7897"
         }
       }
     }
   }
   ```

### 方案3: 查看详细日志

启用详细日志来诊断问题：

```bash
# 启动Gateway并查看详细日志
moltbot gateway --port 18789 --verbose

# 或者查看Agent日志
moltbot logs agent --follow
```

观察：
- 主Agent调用`web_search`时的错误信息
- 为什么工具调用失败
- 子Agent为什么能成功

### 方案4: 配置工具策略

如果确实需要通过子Agent调用（出于安全或架构考虑），可以明确配置：

```json
{
  "agents": {
    "defaults": {
      "tools": {
        // 限制主Agent直接调用某些工具
        "deny": ["web_search"]
      }
    },
    "subagents": {
      "tools": {
        // 子Agent可以访问所有工具
        "allow": ["*"]
      }
    }
  }
}
```

### 方案5: 检查Agent工作空间配置

检查Agent工作空间中的`TOOLS.md`文件，可能定义了工具使用规则：

```bash
# 查看Agent工作空间
ls -la ~/clawd/

# 查看TOOLS.md（如果存在）
cat ~/clawd/TOOLS.md
```

## 📚 参考文档

- [Sub-agents文档](https://docs.clawd.bot/tools/subagents)
- [Session tool文档](https://docs.clawd.bot/concepts/session-tool)
- [工具配置](https://docs.clawd.bot/tools)
- [Gateway安全配置](https://docs.clawd.bot/gateway/security)

## 💡 建议

1. **首先诊断问题**：查看详细日志，确认主Agent工具调用失败的具体原因
2. **检查配置**：确保工具权限配置正确
3. **网络检查**：确认API密钥和网络连接正常
4. **如果确实需要子Agent**：这是正常的设计，子Agent提供了更好的隔离和容错能力

## 🔧 快速诊断命令

```bash
# 1. 检查配置
moltbot config get | jq '.tools'

# 2. 查看Agent状态
moltbot agent --message "test web search" --thinking high

# 3. 查看日志
moltbot logs --follow

# 4. 检查系统状态
moltbot doctor
```
