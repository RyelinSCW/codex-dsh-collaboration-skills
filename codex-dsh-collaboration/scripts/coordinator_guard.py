#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""供用户自选、默认不启用的 Codex PreToolUse 钩子示例（提醒性防误操作，不承诺彻底隔离）。

调用方式：python coordinator_guard.py <会话UUID> <主模型ID> < 钩子事件JSON
仅当 hook_event_name、session_id、model 分别严格等于 PreToolUse、argv 会话UUID、
argv 主模型ID 时检查；无法解析的 argv、UTF-8、JSON 和未命中上下文静默退出 0。
匹配时才可能输出 hookSpecificOutput deny，其余正常判定也静默退出 0；未预期的
内部异常不被吞掉，交由宿主和测试显式暴露。本程序只读取 stdin 的文本并作
正则/字符串分析，不写文件、不联网、不运行外部命令、不执行或求值命令正文。
Bash 规则是常见误操作的启发式提醒，不是安全边界。
"""

import json
import re
import sys

# 写工具按小写比较，兼容宿主的大小写差异；未知工具不拦截。
_WRITE_TOOL_NAMES = frozenset({"apply_patch", "edit", "write"})
_ALLOWED_ROLE_MODELS = {
    "executor": "gpt-6.2-sol",
    "supervisor": "gpt-6.1-terra",
    "writer": "gpt-6.1-terra",
}
# task_name 是唯一任务名：角色基名后可带 _数字 或 _英文描述；fullmatch 只取基名判定角色。
_SPAWN_TASK_NAME_RE = re.compile(
    r"^(executor|supervisor|writer)(?:_(?:\d+|[A-Za-z][A-Za-z0-9]*(?:_[A-Za-z0-9]+)*))?$"
)

_FOOTER = "（提醒性防误操作，不承诺彻底隔离。）"
_WRITE_REASON = "协调守卫：命中写工具 apply_patch/Edit/Write；所需修改应先取得任务授权。" + _FOOTER
_BASH_REASON = "协调守卫：Bash 命令文本疑似写盘或批量操作；只作文本匹配，未执行、未求值。" + _FOOTER
_SPAWN_REASON = (
    '协调守卫：spawn_agent 必须显式 fork_turns="none"，task_name 可带 _数字/_英文描述 后缀；'
    '角色基名仍须严格配型：executor + gpt-6.2-sol + high，或 supervisor/writer + gpt-6.1-terra + high。'
    + _FOOTER
)


def _cmdlet_pattern(names):
    """生成不区分大小写的 PowerShell 命令词匹配；不会编译或执行命令。"""
    joined = "|".join(re.escape(name) for name in names)
    return re.compile(r"(?i)(?<![\w-])(?:" + joined + r")(?![\w-])")


# 这些 PowerShell 命令常见于写盘、改状态或修改系统；宁拦不放过常见形式。
_WRITE_CMDLET_RE = _cmdlet_pattern((
    "Set-Content", "Add-Content", "Clear-Content", "Out-File", "Tee-Object",
    "Export-Csv", "Export-Clixml", "Expand-Archive", "Compress-Archive",
    "Set-Item", "New-Item", "Remove-Item", "Rename-Item", "Move-Item", "Copy-Item",
    "Set-ItemProperty", "New-ItemProperty", "Remove-ItemProperty",
    "Clear-Item", "Clear-ItemProperty", "Set-Acl", "Set-ExecutionPolicy",
    "Start-Transcript", "Stop-Transcript",
    "Install-Module", "Install-Package", "Install-Script", "Save-Module", "Update-Module", "Uninstall-Module",
    "New-Service", "Set-Service", "Remove-Service",
    "Register-ScheduledTask", "Unregister-ScheduledTask", "Enable-ScheduledTask", "Disable-ScheduledTask",
))

# 批量数据读取：即使只是读，也不属于轻量只读抽查。
_BULK_READ_RE = _cmdlet_pattern(("Import-Csv", "Import-Clixml"))
# Get-Content/gc/cat 的普通单文件可读；同段路径含通配符（含引号内）才拦。
# 具体的路径参数检查见 _wildcard_read_denied；这里只匹配命令词，不执行命令。
_READ_COMMAND_RE = re.compile(r"(?i)(?<![\w-])(?:get-content|gc|cat)(?![\w-])")

# Get-ChildItem 的递归列举（含常用别名）；仅不带递归的列举仍放行。
_RECURSIVE_LIST_RE = re.compile(
    r"(?i)(?<![\w-])(?:get-childitem|gci|dir|ls)(?![\w-])"
    r"[^\n|;]*?[ \t]-(?:recurse|r|depth)(?![\w-])"
)
# CMD 风格 dir /s、tree /f；tree 本身也递归。
_CMD_RECURSIVE_RE = re.compile(
    r"(?i)(?<![\w-])(?:dir|tree)(?![\w-])[^\n]*?[ \t]/[sr]\b"
)

# Unix 风格的大范围检索/遍历工具；简单的单文件 grep 不在其中。
_BULK_SEARCH_RE = re.compile(
    r"(?i)(?<![\w-])(?:rg|ripgrep|ag|ack|tree|find)(?![\w-])"
    r"|(?<![\w-])grep(?![\w-])[^\n|;]*?[ \t]-{1,2}(?:r|R|recursive)(?![\w-])"
    r"|(?<![\w-])findstr(?![\w-])[^\n|;]*?[ \t]/s(?![\w-])"
)

# .NET 的 File/Directory 写入 API，以及 PowerShell StreamWriter 等常见写入器。
_DOTNET_WRITE_RE = re.compile(
    r"(?i)\b(?:WriteAll\w*|AppendAll\w*|StreamWriter|CreateText|OpenWrite)\b"
    r"|\b(?:(?:System\.)?IO\.)?(?:File|Directory)\s*\]?\s*(?:\.|::)\s*"
    r"(?:Write\w*|Append\w*|Copy|Move|Delete|Replace|Create\w*|SetAttributes|OpenWrite)\b"
)

# Python 常见显式写函数；其他脚本语言的任意写不在可静态判定范围内。
_PYTHON_WRITE_RE = re.compile(
    r"(?i)(?<![\w-])(?:write_text|write_bytes|"
    r"os\.(?:remove|unlink|rename|replace|mkdir|makedirs|rmdir)|"
    r"shutil\.(?:copy\w*|move|rmtree))\s*\("
)

# Shell/CMD 中常见写盘或删改命令；参数与路径不解析，只做词形提醒。
_SHELL_WRITE_RE = _cmdlet_pattern((
    "del", "erase", "rmdir", "rd", "rm", "mv", "move", "cp", "copy", "xcopy", "robocopy",
    "ren", "rename", "mkdir", "touch", "tee", "truncate", "dd", "ln", "mklink",
    "chmod", "chown", "chgrp", "attrib", "rsync",
))

# PowerShell 的 md 是 mkdir 别名，但 .md 又是常见扩展名，因此只认命令位置的 md。
_MD_COMMAND_RE = re.compile(r"(?im)(?:^|[;|&(\n])[ \t]*md(?=[ \t]|$)")
# 未加引号字节里的输出重定向；排除 ->、=> 与 >= 这类普通符号。
_OUTPUT_REDIRECT_RE = re.compile(r"(?<![->=])>>?(?!>?=)")
# sed 原地改文件；其余编辑器若不是 -i 则只读。
_INPLACE_EDIT_RE = re.compile(
    r"(?i)(?<![\w-])sed(?![\w-])[^\n|;]*?[ \t](?:-i\b|--in-place\b)"
)

# 动态求值或启动新进程可绕过静态词形，按常见入口提醒拦截。
_DYNAMIC_EXEC_RE = re.compile(
    r"(?i)(?<![\w-])(?:invoke-expression|iex|invoke-command|start-process|start-job|eval)(?![\w-])"
)
# 嵌套命令解释器或管道交给解释器执行，无法静态确认其副作用。
_NESTED_SHELL_RE = re.compile(
    r"(?i)(?<![\w-])cmd(?:\.exe)?\b[^\n]*?[ \t]/[ck](?=\s|$)"
    r"|(?<![\w-])(?:pwsh|powershell)(?:\.exe)?\b[^\n]*?[ \t]-(?:command|encodedcommand|c|e)\b"
    r"|(?<![\w-])(?:bash|sh|zsh|dash|ksh|fish)(?:\.exe)?\b[^\n]*?[ \t]-[a-zA-Z]*c[a-zA-Z]*\b"
    r"|\|\s*(?:sh|bash|zsh|dash|ksh|fish|pwsh|powershell|iex)(?:\.exe)?\b"
)
# 内联脚本入口；正常脚本调用（如 check_route.py、peer.mjs）不含这些开关。
_INLINE_CODE_RE = re.compile(
    r"(?i)(?<![\w-])(?:python\d*(?:\.exe)?|py)(?![\w-])[^\n|;]*?[ \t]-c\b"
    r"|(?<![\w-])node(?:\.exe)?(?![\w-])[^\n|;]*?[ \t](?:-e\b|--eval\b)"
    r"|(?<![\w-])(?:perl|ruby|php)(?![\w-])[^\n|;]*?[ \t]-e\b"
)
# 包管理器安装/卸载/更新会写入环境；只匹配常见带写动作的调用形态。
_PACKAGE_WRITE_RE = re.compile(
    r"(?i)(?<![\w-])(?:pip\d*(?:\.exe)?|uv)(?![\w-])[^\n|;]*?[ \t](?:install|uninstall|download)\b"
    r"|(?<![\w-])(?:npm|pnpm|yarn|bun)(?![\w-])[^\n|;]*?[ \t](?:install|i|ci|add|remove|uninstall|update|upgrade|create)\b"
    r"|(?<![\w-])(?:winget|choco|scoop|go|cargo|dotnet)(?![\w-])[^\n|;]*?[ \t](?:install|add|remove|uninstall|update|upgrade)\b"
)
# 下载器写到文件或下载后再执行的常见形态；纯查询不在这一条里。
_TRANSFER_WRITE_RE = re.compile(
    r"(?i)(?<![\w-])wget(?:\.exe)?(?![\w-])"
    r"|(?<![\w-])curl(?:\.exe)?(?![\w-])[^\n]*?[ \t](?:-o|--output|-O|--remote-name)(?=\s|=|$)"
    r"|(?<![\w-])(?:Invoke-WebRequest|Invoke-RestMethod)(?![\w-])[^\n]*?[ \t]-OutFile\b"
    r"|(?<![\w-])(?:Start-BitsTransfer|bitsadmin)(?![\w-])"
)
# 常见破坏性系统命令；有些对普通只读任务也无意义，故直接提醒。
_SYSTEM_DANGER_RE = re.compile(
    r"(?i)(?<![\w-])(?:format|fdisk|mkfs(?:\.[\w-]+)?|diskpart|shutdown|reboot|halt|poweroff|"
    r"taskkill|kill|Stop-Process|takeown|icacls|bcdedit|vssadmin|"
    r"Remove-Partition|Clear-Disk|Format-Volume|Stop-Computer|Restart-Computer)(?![\w-])"
    r"|(?<![\w-])reg(?:\.exe)?[ \t]+(?:add|delete|import|export)\b"
    r"|(?<![\w-])schtasks(?:\.exe)?[ \t]+/(?:create|delete|change|run)\b"
)

_GIT_COMMAND_RE = re.compile(r"(?i)(?<![\w-])git(?:\.exe)?(?=[ \t\n]|$)")
_GIT_GLOBAL_VALUE_OPTIONS = frozenset({
    "-C", "-c", "--git-dir", "--work-tree", "--namespace", "--exec-path", "--config-env", "--super-prefix",
})
# 只有明确无副作用的读查询子命令才放行；其余 git 子命令按提醒策略拦截。
_GIT_READ_ONLY = frozenset({
    "status", "diff", "log", "show", "rev-parse", "rev-list", "ls-files", "ls-tree", "blame",
    "annotate", "grep", "describe", "show-ref", "for-each-ref", "cat-file", "check-ignore",
    "check-attr", "diff-tree", "diff-index", "diff-files", "shortlog", "whatchanged", "name-rev",
    "merge-base", "count-objects", "help",
})


def _here_string_end(text, start):
    """若 start 是 PowerShell here-string 开头则返回结束后索引，否则返回 None。"""
    if start + 1 >= len(text) or text[start] != "@" or text[start + 1] not in "'\"":
        return None
    line_end = text.find("\n", start + 2)
    if line_end == -1 or text[start + 2:line_end].strip():
        return None
    closing = text[start + 1] + "@"
    close_at = text.find("\n" + closing, line_end)
    if close_at == -1:
        return None
    return close_at + 1 + len(closing)


def _quoted_end(text, start):
    """返回从 start 处引号开始、到匹配引号（或文本尾）之后的索引。"""
    quote = text[start]
    j = start + 1
    while j < len(text):
        current = text[j]
        if current == quote:
            return j + 1
        # 双引号内的反引号（PowerShell）与反斜杠（Bash）转义下一字符。
        if quote == '"' and current in "`\\":
            j += 2
            continue
        j += 1
    return len(text)


def _quoted_placeholder(text, start, end):
    """折叠引号内容；只保留是否含通配符的信息，供 Get-Content 批量读判定。"""
    return " __QW__ " if any(char in text[start:end] for char in "*?[") else " __Q__ "


def _mask_quoted(text):
    """把引号/here-string 内的内容折叠成中立占位符，避免把消息正文当命令。

    普通内容折成 __Q__，含通配符的折成 __QW__；只做轻量文本遮蔽，保留引号外命令词
    和参数位置，不执行、不展开变量，也不追求完整 Shell 语法。这样正常 peer 工单
    正文里的关键词或箭头不会被误判，带引号的通配路径仍可被批量读规则识别。
    """
    normalized = text.replace("\r\n", "\n").replace("\r", "\n")
    out = []
    i = 0
    while i < len(normalized):
        if normalized[i] == "@":
            end = _here_string_end(normalized, i)
            if end is not None:
                out.append(_quoted_placeholder(normalized, i, end))
                i = end
                continue
        char = normalized[i]
        if char in "'\"":
            end = _quoted_end(normalized, i)
            out.append(_quoted_placeholder(normalized, i, end))
            i = end
            continue
        out.append(char)
        i += 1
    return "".join(out)


def _strip_literal_path_args(segment):
    """去掉 -LiteralPath 的实参，供通配符检查；其余开关与参数保持原样。

    只识别常见的 -LiteralPath 值写法（空格/冒号），不扩展为完整命令解析器。
    """
    tokens = segment.split()
    kept = []
    skip_literal_values = False
    for token in tokens:
        lower = token.lower()
        if lower == "-literalpath" or lower.startswith(("-literalpath:", "-literalpath=")):
            skip_literal_values = True
            continue
        if skip_literal_values and not token.startswith("-"):
            continue
        skip_literal_values = False
        kept.append(token)
    return " ".join(kept)


def _wildcard_read_denied(text):
    """Get-Content/gc/cat 同命令段的通配路径才拦；-LiteralPath 实参按字面单路径跳过。"""
    for match in _READ_COMMAND_RE.finditer(text):
        rest = text[match.end():]
        segment = re.split(r"[|;&\n]", rest, maxsplit=1)[0]
        remaining = _strip_literal_path_args(segment)
        if any(mark in remaining for mark in ("*", "?", "[", "__QW__")):
            return True
    return False


def _git_subcommand(rest):
    """返回一段 git 命令的子命令（小写）；找不到或已到分隔符则返回 None。"""
    segment = re.split(r"&&|\|\||[;|\n]", rest, maxsplit=1)[0]
    tokens = segment.split()
    index = 0
    while index < len(tokens):
        token = tokens[index].strip("`(){}")
        if not token:
            index += 1
            continue
        if token.startswith("-"):
            if token in _GIT_GLOBAL_VALUE_OPTIONS:
                index += 2      # 跳过带独立值的全局选项，保持其后参数位置
            else:
                index += 1
            continue
        return token.lower()
    return None


def _git_writes(text):
    """检测所有 git 调用中非明确只读的子命令，以及 diff --output 写文件。"""
    for match in _GIT_COMMAND_RE.finditer(text):
        rest = text[match.end():]
        subcommand = _git_subcommand(rest)
        if subcommand is None:
            continue
        segment = re.split(r"&&|\|\||[;|\n]", rest, maxsplit=1)[0]
        if subcommand not in _GIT_READ_ONLY or "--output" in segment:
            return True
    return False


def _bash_denied(command):
    """对 Bash 的 command 做纯文本分析；命中任何常见写/批量模式即提醒拦截。"""
    if not isinstance(command, str) or not command.strip():
        return False
    text = _mask_quoted(command)
    patterns = (
        _WRITE_CMDLET_RE, _BULK_READ_RE, _RECURSIVE_LIST_RE, _CMD_RECURSIVE_RE,
        _BULK_SEARCH_RE, _DOTNET_WRITE_RE, _PYTHON_WRITE_RE, _SHELL_WRITE_RE,
        _OUTPUT_REDIRECT_RE, _INPLACE_EDIT_RE, _MD_COMMAND_RE, _DYNAMIC_EXEC_RE, _NESTED_SHELL_RE,
        _INLINE_CODE_RE, _PACKAGE_WRITE_RE, _TRANSFER_WRITE_RE, _SYSTEM_DANGER_RE,
    )
    for pattern in patterns:
        if pattern.search(text):
            return True
    return _wildcard_read_denied(text) or _git_writes(text)


def _spawn_denied(tool_input):
    """spawn_agent 必须 fork_turns='none'；task_name 的基名决定角色配型，后缀不得换模型。"""
    if not isinstance(tool_input, dict):
        return True
    if tool_input.get("fork_turns") != "none":
        return True
    task_name = tool_input.get("task_name")
    model = tool_input.get("model")
    effort = tool_input.get("reasoning_effort")
    if not all(isinstance(value, str) for value in (task_name, model, effort)):
        return True
    match = _SPAWN_TASK_NAME_RE.fullmatch(task_name)
    if match is None:
        return True
    return model != _ALLOWED_ROLE_MODELS[match.group(1)] or effort != "high"


def _decision(payload, session_id, main_model):
    """仅在事件、会话与主模型都精确匹配时做决定；返回拒绝说明或 None。"""
    if payload.get("hook_event_name") != "PreToolUse":
        return None
    if payload.get("session_id") != session_id or payload.get("model") != main_model:
        return None
    tool_name = payload.get("tool_name")
    if not isinstance(tool_name, str):
        return None
    normalized = tool_name.lower()
    if normalized in _WRITE_TOOL_NAMES:
        return _WRITE_REASON
    if normalized == "bash":
        tool_input = payload.get("tool_input")
        if isinstance(tool_input, dict) and _bash_denied(tool_input.get("command")):
            return _BASH_REASON
    elif normalized == "spawn_agent":
        if _spawn_denied(payload.get("tool_input")):
            return _SPAWN_REASON
    return None


def _read_payload():
    """从 stdin 读 UTF-8 JSON；bytes 路径避免 Windows 控制台代码页干扰中文。"""
    buffer = getattr(sys.stdin, "buffer", None)
    if buffer is not None:
        raw = buffer.read().decode("utf-8-sig", errors="strict")
    else:
        raw = sys.stdin.read()
    return json.loads(raw)


def _emit_deny(reason):
    """按 PreToolUse 的 hookSpecificOutput 形状向 stdout 写 UTF-8 拒绝 JSON。"""
    document = {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }
    }
    message = json.dumps(document, ensure_ascii=False, separators=(",", ":")) + "\n"
    buffer = getattr(sys.stdout, "buffer", None)
    if buffer is not None:
        buffer.write(message.encode("utf-8"))
        buffer.flush()
    else:
        sys.stdout.write(message)
        sys.stdout.flush()


def main(argv=None):
    """入口：可识别的畸形输入或上下文未匹配时静默返回；只有拒绝才输出 JSON。

    这里只处理输入解码/JSON 解析错误，内部异常必须向上冒泡，不能静默当作放行。
    """
    args = sys.argv if argv is None else argv
    if len(args) != 3 or not args[1] or not args[2]:
        return 0
    try:
        payload = _read_payload()
    except (UnicodeDecodeError, json.JSONDecodeError):
        return 0
    if not isinstance(payload, dict):
        return 0
    reason = _decision(payload, args[1], args[2])
    if reason is not None:
        _emit_deny(reason)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
