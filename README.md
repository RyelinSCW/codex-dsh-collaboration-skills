# Codex × DSH Collaboration Skills

面向 Codex 与 DeepSeek Harness（DSH）的 Agent Skills 集合，包含两个可独立使用、也可组合使用的技能。它们想解决的不是单次问答，而是**把多个 AI 角色组织起来，围绕同一份交付物执行、独立复核、交替修改，直到收敛**。

- **`codex-dsh-collaboration`**：在 `executor-supervisor-debate` 的基础上扩展为 Codex × DSH 双端协作，由 Codex 侧 Assistant 拆分任务，按“推理 / 实做 / 写作”三类选择执行者和复核者，组织两端按同样的讨论方式收敛。
- **`executor-supervisor-debate`**：由 DSH Assistant 主调度，让 Executor（执行者）和 Supervisor（独立复核者）自动交替审查、修改，直到双方达成一致；默认由 Codex 侧承担独立复核。

**English overview:** Two Agent Skills for organizing multi-agent collaboration with independent review. `executor-supervisor-debate` runs a DSH-led Executor / Supervisor / Scribe review loop until consensus, with version binding, mechanical gates, and explicit routing constraints. `codex-dsh-collaboration` builds on that pattern across Codex and DeepSeek Harness (DSH), routing reasoning, implementation, and writing work between the two sides. Each skill is self-contained under its own directory; see its `SKILL.md` and `references/` for the full operating protocol.

## 这个仓库在做什么？

一句话：**让一个 AI 干活，让另一个 AI 独立审查，再由 Assistant 组织他们反复讨论，直到结果真正收敛。**

它来自我对日常使用 AI Agent 的流程归纳。单个模型很容易出现自己发现不了的幻觉、遗漏和盲点；简单地让几个模型聊几句，也常常变成泛泛而谈。这里做的事情是把“分工—执行—复核—返工—再复核”写成一套有角色、有轮次、有交付标准的流程，使审查可以被追踪、被恢复，而不是依赖某个模型临场发挥。

两个技能共享同一个核心循环：

```text
用户给出任务
    ↓
Assistant：拆分任务、确定依赖与验收标准、调度并中转
    ↓
Executor：产出初稿，按复核意见修改
    ↓
Supervisor：独立审查、列出问题与待办（按技能约定直接修改或只读给出纠正）
    ↓
（Executor 回应/返工 → Supervisor 再复核，直到收敛）
    ↓
Assistant：确认收敛、完成协议要求的收尾与交付
```

- **`executor-supervisor-debate`** 先把这套“执行者 ↔ 独立复核者”的交替讨论做扎实；执行主要发生在 DSH 侧，独立监督默认交给 Codex 侧。
- **`codex-dsh-collaboration`** 是它的双端协作升级版：不仅问“怎么复核”，还先问“这项任务该由哪一侧、哪个模型来做、哪一侧来复核”，并把高推理、实做、写作三类工作放进同一套收敛流程。

## 包含的技能

### `executor-supervisor-debate`

[技能入口](executor-supervisor-debate/SKILL.md)

**一句话：** 让 Executor 负责干活、Supervisor 负责独立复核与纠错、Assistant 负责调度与中转，自动反复讨论直到双方达成一致，以期减少 AI 产出中的幻觉和隐患。

这个技能来自我对日常使用 AI Agent 的流程归纳。开启技能后，用户先联系 DSH Assistant（D）；D 是唯一入口、主调度者和最终交付者。D 把任务交给 DSH 侧唯一 Executor（E），E 完成初稿、代码、数据等主要工作；E 交稿后，D 把结果转给独立 Supervisor（S）。S 审查、监督、纠错，能直接改的地方直接改，并把问题、修改和建议整理成条目与待办；D 再把这些意见转回 E。E 逐条审核 S 的修改，进一步补充、修改，再交回 S 复审。如此反复，直到没有新增问题、双方达成共识。

按一次典型任务的视角：

1. **D 调度**：确认目标、交付物和运行配置，建立讨论台账与恢复点，把任务派给 DSH 侧唯一 E。
2. **E 执行**：产出初稿、代码或数据，并保留实际执行和验证的证据。
3. **S 复核**：默认由 Codex 侧承担，独立审查产物，直接修改，并写出条目、异议与待办。
4. **交替讨论**：D 把 S 的条目交回 E；E 先改文件再逐条回应；D 验收后交回 S 复审。重复这一过程，直到满足早停条件。
5. **誊写与交付**：D 在收敛后亲自誊写；默认由 Codex 侧新开的 Scribe（誊写监督）做只读全文复核，通过并完成收尾检查后 D 向用户交付。

简单说，它的目的就是**自动化地让 AI 审查 AI 所做的工作**：独立角色、直接修改、逐条回应和可核对版本，都是为了让幻觉、遗漏和实现隐患尽量暴露出来，而不是停留在“看起来差不多”。

- 默认监督路由：Supervisor / Scribe 由 Codex 侧承担，经 DSH 宿主的 `peer_*` 工具和 `codex-desktop` 适配器通信；只有存在明确证据表明 Codex 额度耗尽时，才允许 D 启动本地补位实例。
- 支持标准配置（E 为 D 的独立子代理）和兼任配置（D 本人作为 E 执行）；无论哪种配置，S 都必须保持独立，不能由 D 自任，也不能审自己的稿。
- 覆盖 Markdown / 纯文本交付物（模式 A，正文与讨论同文件）和 `.tex` 等非 Markdown 交付物（模式 B，独立 `.review.md`）。
- 提供版本核对（`version_id.ps1`）、契约检查（`check_contract.ps1`）和待办派生（`derive_pending.ps1`），配合 `.esd/` 台账、早停、机械门与 F 誊写留痕；这套机制降低但不能绝对消除模型错误，最终取舍仍由用户裁决。

### `codex-dsh-collaboration`

[技能入口](codex-dsh-collaboration/SKILL.md)

**一句话：** 把一项科研、编程或写作任务放到 Codex 和 DSH 两端共同完成：一侧负责执行，另一侧负责独立复核，两端 Assistant 负责拆分任务、串行派工和传递结果，直到通过验收。

它是 `executor-supervisor-debate` 技能的双端进阶版本。用户把任务交给 Codex 侧 Assistant（C）；C 先判断任务类型、拆分出子问题、约定依赖和验收标准，再让两端的 Assistant 分别调度本端角色，跨端派工和结果传递由 C、D 中转。C 和 D 自己不写业务内容，只负责拆分、派工、中转、检查流程和向用户交付；真正的产出由负责执行的 Executor 或写作主笔完成，技术验收由不参与写稿的独立 Supervisor 完成。

根据任务性质，技能把工作分成三种模式：

| 模式 | 适合的任务 | 执行者 | 独立复核者 |
|---|---|---|---|
| I 推理 | 关键科学/技术判断、机制论证、方案设计、疑难分歧 | Codex 侧高推理模型（默认 sol 模型） | DSH 侧 Supervisor |
| II 实做 | 写代码、跑计算、处理数据与文件、格式整理等 | DSH 侧 Executor | Codex 侧 Supervisor（默认 terra 模型） |
| III 写作 | 报告、论文/讲义段落、面向用户的说明文档 | Codex 侧 Terra 主笔；DSH 侧 Executor 负责备料 | DSH 侧 Supervisor；必要时由 C 侧 Supervisor 附审 |

当前技能里，C 侧推理默认使用 `gpt-6.2-sol`，C 侧复核与主笔默认使用 `gpt-6.1-terra`，DSH 侧派工默认走 `deepseek-v4.1-flash`；具体以 `SKILL.md` 和目标环境的实际可用模型为准。

三种模式不是互斥的：同一任务可以在 I、II、III 之间交错切换，例如实现过程中遇到关键判据分歧时，临时插入一轮 I 类推理。不论哪种模式，都遵循相同的收敛逻辑：执行者提交初稿和证据，独立复核者独立审查、逐条提出问题并给出有依据的纠正或替代方案，执行者逐条回应、返工，再由复核者复审，直到没有新增问题并通过验收。这里的 Supervisor 保持只读，不替执行者改稿。核心目的和 `executor-supervisor-debate` 一致：让 AI 审查 AI 的工作，尽量暴露幻觉、逻辑漏洞和实现隐患。

- 强调先只读回读、再放写权；同一文件同一时刻只允许一名写者，交接前核对版本与写权限，并保留可找到的持续正文。
- 以实际 SHA-256 绑定文件版本，验收记录与用户正文分离；提供可选的 `coordinator_guard.py` 误写提醒示例（默认不启用，不是安全边界）。
- 包含路由、派工、交付、恢复等分角色手册，以及 rollout 路由检查、DSH 错误元数据提取等只读辅助脚本。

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
