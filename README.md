# Codex × DSH Collaboration Skills

面向 Codex 与 DeepSeek Harness（DSH）的 Agent Skills 集合，包含两个可独立使用、也可组合使用的技能：

- **`codex-dsh-collaboration`**：Codex 与 DSH 双端任务拆分、分工、证据与同版验收。
- **`executor-supervisor-debate`**：由 DSH Assistant 主调度，组织 Executor、Supervisor 与誊写监督交替复核。

> 本仓库只包含技能说明、参考手册、模板和辅助脚本，不包含 Codex / DSH 宿主本身，也不包含账号令牌、API Key 或私人会话数据。

**English overview:** Two Agent Skills for (1) cross-harness collaboration between Codex and DeepSeek Harness (DSH), and (2) a DSH-led Executor / Supervisor / Scribe review loop with version binding, mechanical gates, and explicit routing constraints. Each skill is self-contained under its own directory; see its `SKILL.md` and `references/` for the full operating protocol.

## 包含的技能

### `codex-dsh-collaboration`

[技能入口](codex-dsh-collaboration/SKILL.md)

用于在 Codex 侧 Assistant（C）与 DSH 侧 Assistant（D）之间拆分科研、编程和写作任务，并由独立 Supervisor 复核：

- 支持推理（I）、实做（II）、写作（III）三种协作模式，按模式分配执行者与独立复核者。
- 强调先只读回读、再放写权的派工顺序，以及单写者、串行交接和可找到的持续正文。
- 以实际 SHA-256 绑定文件版本，验收记录与用户正文分离；提供可选的 `coordinator_guard.py` 误写提醒示例（默认不启用，不是安全边界）。
- 包含路由、派工、交付、恢复等分角色手册，以及 rollout 路由检查、DSH 错误元数据提取等只读辅助脚本。

### `executor-supervisor-debate`

[技能入口](executor-supervisor-debate/SKILL.md)

用于把「Executor 产出 → Supervisor 独立复核并直接修改 → Executor 回应/再改」组织成可审计的交替轮次：

- DSH Assistant（D）是唯一入口、主调度者和对用户交付者；Executor（E）负责实际产出，Supervisor（S）独立复核，Scribe 在誊写后做只读全文复核。
- 默认由 Codex 侧承担 Supervisor / Scribe，经 DSH 宿主的 `peer_*` 工具和 `codex-desktop` 适配器通信；仅在有明确证据表明 Codex 额度耗尽时，才允许 D 启动本地补位实例。
- 覆盖 Markdown / 纯文本交付物（模式 A，正文与讨论同文件）和 `.tex` 等非 Markdown 交付物（模式 B，独立 `.review.md`）。
- 提供版本核对（`version_id.ps1`）、契约检查（`check_contract.ps1`）和待办派生（`derive_pending.ps1`），配合 `.esd/` 台账、早停、机械门与 F 誊写留痕。

## 仓库结构

```text
.
├── README.md
├── LICENSE
├── .gitignore
├── codex-dsh-collaboration/
│   ├── SKILL.md
│   ├── agents/
│   │   └── openai.yaml
│   ├── references/
│   │   ├── c-executor.md / c-supervisor.md
│   │   ├── d-executor.md / d-supervisor.md
│   │   ├── deliverable.md
│   │   ├── dispatch.md
│   │   ├── guard.md
│   │   ├── recovery.md
│   │   ├── routing.md
│   │   └── terra.md
│   └── scripts/
│       ├── check_route.py
│       ├── coordinator_guard.py
│       └── dsh_errors.py
└── executor-supervisor-debate/
    ├── SKILL.md
    ├── RULES.md
    ├── agents/
    │   └── openai.yaml
    ├── references/
    │   ├── channel-ledger.template.md
    │   ├── codex-channel.md
    │   ├── codex-desktop-smoke.md
    │   ├── deliverable-requirements.md
    │   ├── dispatch-template.md
    │   ├── models.template.yaml
    │   ├── protocol.md
    │   └── roles/
    │       ├── assistant.md
    │       ├── executor.md
    │       ├── scribe.md
    │       └── supervisor.md
    └── scripts/
        ├── check_contract.ps1
        ├── derive_pending.ps1
        ├── version_id.ps1
        └── _fields.ps1
```

## 安装

先克隆仓库：

```bash
git clone https://github.com/RyelinSCW/codex-dsh-collaboration-skills.git
cd codex-dsh-collaboration-skills
```

本仓库是技能源码集合，不负责安装宿主。请把技能目录复制到你的宿主会扫描的 `skills` 目录；具体路径以所用 DSH / Codex 版本为准。常见位置包括 `~/.dsh/skills/`（DSH）和 `~/.agents/skills/`（通用 Agent Skills 目录）。

Linux / macOS 示例（二选一，不要在同一宿主会同时扫描的两个目录里重复安装同名技能）：

```bash
# 安装到 DSH 技能目录
mkdir -p ~/.dsh/skills
cp -R codex-dsh-collaboration ~/.dsh/skills/
cp -R executor-supervisor-debate ~/.dsh/skills/
```

```bash
# 或安装到通用 Agent Skills 目录
mkdir -p ~/.agents/skills
cp -R codex-dsh-collaboration ~/.agents/skills/
cp -R executor-supervisor-debate ~/.agents/skills/
```

Windows PowerShell 示例：

```powershell
New-Item -ItemType Directory -Force "$HOME\.dsh\skills" | Out-Null
Copy-Item -Recurse .\codex-dsh-collaboration "$HOME\.dsh\skills\"
Copy-Item -Recurse .\executor-supervisor-debate "$HOME\.dsh\skills\"
```

安装后重启宿主或重载技能列表，确认能看到 `codex-dsh-collaboration` 与 `executor-supervisor-debate`。

## 使用

在支持技能调用的宿主中，直接点名技能并给出任务，例如：

```text
请使用 $codex-dsh-collaboration 把这项任务拆分给 Codex 与 DSH，安排执行和独立复核，并给出验收记录。
```

```text
请使用 $executor-supervisor-debate 对 report.md 做 Executor/Supervisor 交替复核，最多 5 轮。
```

`executor-supervisor-debate` 约定由用户先联系 DSH Assistant（D），再由 D 派发和执行整个讨论流程；运行前需确认 DSH 宿主提供 `peer_*`、`subagent`、`send_message`、`list_agents`、`list_subagent_models` 等所需工具，并具备技能中指定的 Codex 适配器。

## 运行条件与注意

- **无强制安装依赖**：仅阅读或安装技能不需要额外依赖。
- **Python**：`codex-dsh-collaboration/scripts/` 下的脚本使用 Python 3 标准库；其中 `dsh_errors.py` 在读取 `.zstd` 日志时需要可选模块 `zstandard`。
- **PowerShell**：`executor-supervisor-debate/scripts/` 下的脚本为 PowerShell 脚本，示例命令按 Windows PowerShell 5.1 写法给出。
- **宿主与模型**：技能保留了原设计中的默认路由、模型名和适配器约束（例如 `gpt-6.1-sol`、`codex-desktop` 等）。换到其他环境前，请先核对宿主实际可用的 harness、模型和工具，并在 fork 中按需调整 `references/models.template.yaml` 及相关协议文本。
- **原样底稿**：`executor-supervisor-debate/RULES.md` 是用户原样底稿，按技能约定保持只读；执行时以其上层协议为准。
- **运行产物**：任务运行生成的 `.esd/`、`*.bodyhash` 和调试日志等已被 `.gitignore` 排除，不应提交到仓库。
- 脚本与流程请先在目标环境中小范围验证；本项目不承诺适配所有 DSH / Codex 版本。

## 许可证

本仓库采用 [MIT + No Capture License (MITNC-1.1)](LICENSE) © 2026 RyelinSCW。

- `NC` 指 **No Capture**，不是 NonCommercial；对非 Excluded Party，商业使用、fork 和再分发仍然允许。
- 该许可证属于 **source-available**，并非 OSI 认可的开源代码许可证；GitHub 会将其显示为 `Other`。
- 许可证正文取自 [the-shop/mitnc v1.1](https://github.com/the-shop/mitnc/blob/v1.1/LICENSE)，仅将版权人替换为 `RyelinSCW`。
- 许可证不构成法律意见。
