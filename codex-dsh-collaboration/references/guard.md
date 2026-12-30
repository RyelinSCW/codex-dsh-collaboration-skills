# Codex PreToolUse 防误写提醒（可选）

`../scripts/coordinator_guard.py` 是可选的防误写提醒，**不自动启用，不是安全边界，也不保证隔离**。本技能不安装、不注册它；只有用户自行配置、启用并信任后才可能生效。官方文档：<https://learn.chatgpt.com/docs/hooks>

## 触发与动作
只有 `hook_event_name="PreToolUse"`，且载荷 `session_id`、`model` 分别与命令行传入的会话 UUID、主模型 ID 逐字相等才检查。其他事件、上下文不匹配、参数数量或空值错误、UTF-8/JSON 解析失败或非对象输入会静默退出 0；未预期内部异常会抛出，由宿主或测试处理。匹配后按忽略大小写的 `tool_name` 判定：`apply_patch`、`Edit`、`Write` 一律拒绝；`Bash` 只对 `tool_input.command` 做纯文本词形匹配；`spawn_agent` 仅在 `fork_turns="none"` 时继续检查，否则直接拒绝。例如省略 `fork_turns`（试图默认继承）或设为其他值都会被拒绝。

`spawn_agent` 的 `task_name` 必须以 `executor`、`supervisor`、`writer` 为基名：可无后缀，或加 `_数字`（至结尾）或 `_英文描述`（字母开头，可含数字及下划线分段），例如 `supervisor_02`、`writer_review_2`。基名决定允许模型（`executor` 一路，`supervisor`/`writer` 共用另一路，具体见脚本 `_ALLOWED_ROLE_MODELS`），`reasoning_effort` 均须为 `high`，后缀不能改变配型。例如 `task_name="supervisor_02"`、`model` 填脚本为 `supervisor` 指定的模型、`reasoning_effort="high"` 且 `fork_turns="none"` 可放行；同一任务名配 executor 的模型或 effort 非 `high` 会被拒绝。

`Bash` 规则主要拦常见写盘或删改命令、PowerShell 写 cmdlet 与 .NET/Python 显式写函数、输出重定向、`sed -i`、递归列目录、批量读取或搜索（`rg`、`find`、`tree` 等）、`Get-Content`/`gc`/`cat` 通配路径、内联或嵌套解释器、包管理安装更新、下载落盘、危险系统命令，以及除白名单只读子命令外的 `git` 和 `git diff --output`。`Get-Content`/`gc`/`cat` 命令段中出现通配符（含引号内 `*`、`?`、`[`）即拦，`-LiteralPath` 的实参跳过；命令只做文本匹配，不执行也不求值。

## 不覆盖与局限
只有部分 shell 调用进入 PreToolUse；MCP、其他工具及未覆盖的 shell 路径可绕过，脚本也不拦未知工具。Bash 不解析完整参数或路径、不分析被调脚本内部；引号或 here-string 正文被遮蔽，编码、变量、别名、混淆或未列出的二进制可能漏拦。宽泛词形也会误拦：`rg`、`find`、`tree` 等只读搜索，部分只读 git 子命令，以及已获授权的写入或无害重定向。

Codex 子代理钩子可能沿用父会话 `session_id`；若载荷 `model` 也等于所配主模型，同模型子代理也可能被检查。聊天名不能当会话 ID，命令行参数须用真实 UUID 和主模型 ID 替换占位符。

## 可选最小 config.toml 片段
仅在用户自行选择时使用；保留原配置并手工合并，切勿覆盖。`matcher` 是匹配 `tool_name` 的正则（`Edit`/`Write` 是 `apply_patch` 的别名），`timeout` 单位为秒。将四个 `<...>` 占位符替换为实际的 Windows 绝对路径、会话 UUID 和主模型 ID：

```toml
[[hooks.PreToolUse]]
matcher = "^(Bash|apply_patch|Edit|Write|spawn_agent)$"

[[hooks.PreToolUse.hooks]]
type = "command"
command = '"<PYTHON_EXE_WIN_ABS_PATH>" "<GUARD_SCRIPT_WIN_ABS_PATH>" "<SESSION_UUID>" "<MAIN_MODEL_ID>"'
timeout = 10
```

本技能不会代为启用或注册。请自行核实 hooks 已启用，用官方 `/hooks` 审核并信任此命令钩子；回退时移除这段配置或禁用 hooks，并确认生效。
