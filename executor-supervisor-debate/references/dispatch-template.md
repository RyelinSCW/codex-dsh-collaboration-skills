# 派活与发信模板（dispatch-template）

> 只读本文件的角色：DSH Assistant（D）。路径相对技能根；`<...>` 是槽位，由 D 用本次任务的真实值替换。**只填槽，不改写规则**；用户原话必须逐字放入指定槽，不得转述代替。
>
> 监督对象与路由：DSH 侧 Executor（E，标准配置为 D 用 `subagent` 创建的下属；兼任配置为 D 本人，不发 E 消息）；**默认 Codex 路线**下 Supervisor（S，固定一个 Codex 通道线程）与 Scribe（每个 `(F<n>)` 周期新线程），由 D 用 `peer_*` 发信（§1–§4）。**仅明确 Codex 额度耗尽证据时**，按 `references/protocol.md` §0.3 改由 D 用 `subagent` 起本地独立补位 S / 每 F 新建本地只读 Scribe，经 `send_message` 派活、最终回复 D（§5.5）。两条路线不并发、不混用；本地补位不用 `peer_*`、thread_id、native_session_id、四核或 ESD 信封。信封、游标、版本定义见 `references/codex-channel.md`；角色与路由见 `references/protocol.md` 与 `references/roles/*.md`。

## 0. 占位符与公共约定

| 占位符 | 含义 |
| --- | --- |
| `<SKILL>` | 技能根（含 `SKILL.md` 的本目录） |
| `<WORKDIR>` | 共享工作目录；Codex 线程的 `context.cwd` 就是它，正文中一律给相对路径 |
| `<TASK-ID>` | 任务号（如 `II-ESD-xxxx-1`） |
| `<MODE>` | `A`（md 同文件）或 `B`（独立 `.review.md`，非 md 交付物） |
| `<DOC>` | 讨论文档：模式 A 为交付 md 本身；模式 B 为 `<交付物名>.review.md` |
| `<DELIV>` | 模式 B 的外部交付物（如 `main.tex`）；模式 A 不单独列 |
| `<ROUND>` | `R<n>`、`U<n>` 或 `F<n>` |
| `<REQUEST-ID>` | 一次任务内唯一，建议 `ESD-<短任务码>-<三位序号>`；补正用新号（Supervisor 用 `GATE-FIX`；Scribe 用 `SCRIBE-RECHECK`），旧请求号不重发 |
| `<VERSION-ID>` | `scripts/version_id.ps1` 对受控文件集算出的复合 SHA-256 |
| `<FILES-BLOCK>` | `version_id.ps1` 输出 `FILES:` 下的 `- <相对路径> = <sha256>` 行，逐行原样贴入 |
| `<USER-WORDS>` | 用户本轮原话（逐字，可多行） |
| `<ROLE>` / `<KIND>` | 信封中的角色与请求类型，见 §1.1 |

**默认 Codex 路线 D 发信前固定动作**：写请求原文到 `.esd/requests/<REQUEST-ID>.md` → 运行 `version_id.ps1 -Root '<WORKDIR>' -Path <受控文件...>` 得 `<VERSION-ID>`/`<FILES-BLOCK>` → 台账记 `PREPARED`（仅表示本地请求已备好，**不证明尚未发送或远端未收到**）→ 按 `references/codex-channel.md` §6.2 过四核 → 发送 → 记 `seq` 与游标 → `WAITING`。正式请求只用 `peer_send` 发送一次；`peer_ask` 只用于 HELLO。若在 `PREPARED` 与 `SENT` 间中断，按 `REQUEST-ID` 到原线程（已知 `thread_id`）`peer_thread get` 核对：已有该请求消息就按已发送处理并续读；未明停手报用户，不得据 `PREPARED` 重投或重发。**本地补位路线**不用本段 ESD 信封、`PREPARED`、`peer_send` 或四核：D 记录 `subagent` 返回的实例名/描述及 `list_agents` 可读状态，经 `send_message` 派活并记录实际消息编号；详见 §5.5 与 `references/protocol.md` §0.3。

**受控文件集**：该请求明确列出、交给该角色读或改的文件，至少含讨论文档/交付物及可能被 S 直接改的代码/脚本/数据记录；用相对路径，不用通配符，不搞全仓库。模式 B 的 review.md 在 S 建出之前不在输入集，建出后必须进入输出集与后续输入集。

## 1. 公共积木

### 1.1 Codex 信封头（HEAD；只用于默认 Codex 路线）

Codex 正式请求文本 = 下列信封（替换字段）+ 空行 + 场景正文槽。首行决定线程标题，因此 `<REQUEST-ID>` 必须稳定、唯一。

```text
[ESD-REQUEST] <REQUEST-ID> <ROLE> <KIND>
REQUEST-ID: <REQUEST-ID>
ROLE: <ROLE>
REQUEST-KIND: <KIND>
TASK-ID: <TASK-ID>
DOCUMENT: <DOC>
ROUND: <ROUND>
REPLY-TO: <上一相关请求号或 none>
INPUT-VERSION: <VERSION-ID 或 HELLO 的 none>
INPUT-FILES:
<FILES-BLOCK 或 HELLO 的 none>
[END-ESD-REQUEST]

<正文槽>
```

| 场景 | `ROLE` | `KIND` | `ROUND` | `REPLY-TO` |
| --- | --- | --- | --- | --- |
| 建 Supervisor 线程 | Supervisor | HELLO | none | none |
| S 首轮 R1 | Supervisor | REVIEW | R1 | none |
| S 后续轮次 | Supervisor | REVIEW | R<n> | none |
| S 用户回答后继续 | Supervisor | REVIEW | 原 R<n> 或 U<n> | 阻塞/提问请求号 |
| S 补正门未过/回信缺失/版本对账 | Supervisor | GATE-FIX | 原 ROUND | 被补正的请求号 |
| S 交付后追问复核 | Supervisor | REVIEW | U<n> | none |
| 建 Scribe 线程 | Scribe | HELLO | none | none |
| Scribe 首次送检 | Scribe | SCRIBE-REVIEW | F<n> | none |
| Scribe 后续复送（同 F、同线程） | Scribe | SCRIBE-RECHECK | F<n> | 上次送检请求号 |

- `HELLO` 是唯一用 `peer_ask`、且 `INPUT-VERSION`/`INPUT-FILES` 为 `none` 的请求；正式工作一律 `peer_send`。
- 每次发送（含 S 的 `GATE-FIX`、Scribe 的 `SCRIBE-REVIEW`/`SCRIBE-RECHECK` 与复送）都生成新 `<REQUEST-ID>`；续读旧请求不换号、不重发。**任何 `peer_send` 前先按 `references/codex-channel.md` §6.2 过四核（原生终态、无在途写入、版本、写权）；任一未明只续读，不能新发或重发。** 誊写监督的补正/复送/版本对账只用 `SCRIBE-RECHECK`，不用 `GATE-FIX`。`PARTIAL-WORK` 或版本冲突时旧签失效：先按通道手册 §6.2 确认终态、无在途并本地核明变更归属，冻结当前实测版本为新补正输入，再以冻结版本重过四核；归属不明即停止。
- D 必须在发出前设置 `harness` 为 **`codex-desktop`**（默认固定，不得自动改用 headless `codex` 或其他 harness）。HELLO 的 `peer_ask` 先按 `references/codex-desktop-smoke.md` 做只读预检，并**显式传 `harness: "codex-desktop"`、`model: gpt-6.1-sol`、`reasoning_effort: high`**；正式 `peer_send` 不能逐次覆盖模型/档位，沿用线程建立时的值。**HELLO 回信到达即核完整 `ESD-REPLY` 信封（含 `TASK-ID`/`ROUND`/`REPLY-TO` 等必填字段；缺任一不得 `ACCEPTED`）与 READY 硬门：`reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`**；不满足即 `SESSION-UNVERIFIED`/`SESSION-BROKEN`，停报，该线程不得投入工作。通过后记 `thread_id`/`native_session_id` 基线，并按 `references/protocol.md` §0.3 记录请求值与返回字段；返回字段可能只是回显，实际模型/档位无独立证据时记未知并继续（不替代 sessionId 硬门）；明确拒绝或可靠证据显示实际值不符即停报。`codex-desktop` 不可用、启动失败、helper/代理/重载异常按通道手册 §0.4 留证停报，不切本地、不判额度；动态能力以 `peer_status` 实际返回为准，不把本机列表/版本/线程写死为永久事实。

### 1.2 回信验收（默认 Codex 路线共用；本地补位见 §5.5）

只接受 **同一线程、同一 `REQUEST-ID`、一条完整 `ESD-REPLY`**（模板与状态规则见 `references/codex-channel.md` §3）。D 按顺序：核信封/角色/任务号/轮次/`REPLY-TO` → 用 `version_id.ps1` 重算并核对 `INPUT-VERSION`、`OUTPUT-VERSION`、`OUTPUT-FILES` → 读正文/问题卡 → 跑机械门与人工闸门。不通过不得推进；按通道手册 §7 处理，需要补正时先按通道手册 §6.2 过四核（未明只续读）：Supervisor 用 §3.5 的 `GATE-FIX`；Scribe 只用 `SCRIBE-RECHECK`（§4.3），不用 `GATE-FIX`。若磁盘已变，先按通道手册 §6.2 冻结当前实测版本并核明归属，归属不明即停止。Codex 回信正文不贴进讨论区。**本地补位路线不经本段验收**：不要求 `ESD-REPLY`、`thread_id` 或四核；D 以 `subagent` 实例、`list_agents` 可读状态、实际派活/终态消息编号为身份与终态证据，按 §5.5 与 `references/protocol.md` §0.3 验收，仍须核版本、磁盘、写权、职责与权限。

### 1.3 用户原话块（所有涉及用户要求/补充的场景）

```text
【用户原话（逐字，不得改写）】
<USER-WORDS>
```

用户跳过某问题：写“用户跳过该问题（未选择）”；不代选、不把推荐当默认。

### 1.4 DSH 消息的固定抬头（发给 E 时）

```text
【任务】<TASK-ID>；模式 <MODE>；讨论文档 <DOC>；<模式 B：交付物 <DELIV>；>工作目录 <WORKDIR>；技能根 <SKILL>
【你的角色】DSH 侧 Executor（E）。你只在本机 DSH 侧工作；Supervisor 与誊写监督默认在 Codex 侧，由 D 联系（仅 Codex 明确额度耗尽时按 protocol §0.3 由 D 起本地补位，与你无关）。你不调用 peer_*、不联系 Codex、不联系用户、不派生代理。完成后用 send_message 回 D。
```

## 2. 派活给 DSH 侧 Executor（E）

> **标准配置**才发这些消息。兼任配置下 D 本人按 `references/roles/executor.md` 做，不创建 E，也不发“给自己的派活”。所有 E 消息用 `send_message` 发到同一固定 E 实例；只有 §2.1 首次用 `subagent`。

### 2.1 首次创建 E（标准配置；常规唯一给角色创建的 `subagent`；另有 §5.5 本地补位）

`subagent` 的 `description` 用固定可辨的短描述（台账记下返回的 agent 名/描述）；`prompt` 用下面全文（填槽）：

```text
<§1.4 固定抬头>

【配置】标准：你是独立 DSH 侧 Executor，由 DSH Assistant 调度；默认监督在 Codex 侧（仅 Codex 明确额度耗尽时按 protocol §0.3 由 D 起本地补位，与你无关）。一个讨论文档只用一个固定 E（你）；后续续接仍是你。
【先读】<SKILL>/references/protocol.md、<SKILL>/references/roles/executor.md、<SKILL>/references/deliverable-requirements.md；再读 <SKILL>/RULES.md（用户底稿，冲突以协议为准）。本请求不要求你读 codex-channel；不要调用 peer_*。
【任务与范围】
- 任务号：<TASK-ID>；模式：<MODE>；工作目录：<WORKDIR>。
- 讨论文档：<DOC>；<模式 B：交付物：<DELIV>；>本次可写：<交付物/代码/数据/图表/讨论文档路径清单>；除此之外不改。
- 交付要求：<一句话说明交付物形态、章节/脚本/数据/运行要求；完整硬项见 deliverable-requirements，不省略>。
- 运行环境：<可用工具/数据/时间/资源约束；未知写“未知，自己先核查”>。
【用户原话（逐字，不得改写）】
<USER-WORDS>
【本轮 = 初稿（R0，不是讨论轮）】
- 先按 E 手册 §0 判档（只出方案 / 方案+验证 / 要结果）；默认方案+验证，能本地验证先跑，真实留痕“跑了 <命令> → <产物>”。缺关键信息按提问卡格式回 D，不猜。
- 模式 A：在 <DOC> 写正文（像最终答卷）+ 一条 `<!-- ═══ 正文结束 ═══ -->` 栅栏；**不要写讨论块、不要写待办、不要写 `## (R1)`**，S 的 R1 会由 D 发到默认 Codex 侧（或按 protocol §0.3 的本地补位路线）后写入。
- 模式 B：先产出 <DELIV>（如 .tex），确保能编译/验证；**不要创建 `<DOC>`**，它由 S 在 R1 创建。
- 需要 S 复核的正文/交付物与运行证据放在共享工作目录，路径写清。
【完成后回 D 一条】
- 改了哪些文件（相对路径）；跑了什么命令 → 产物/关键结果（含失败/未执行）；尚未完成/阻塞（用户裁决|集群资源|外部依赖）；若有提问卡按协议 §10.3 原样附上。只回必要事实，不写长篇日志。
```

### 2.2 后续轮次交接给 E

```text
<§1.4 固定抬头>
【轮次】当前 `<ROUND>`；同一文档固定 E（你）续接，不重建、不换人、不写别的文档。
【先读】<DOC> 最新全文（<模式 B：<DELIV> 当前全文；>）与 S 刚写入的讨论块/改后的文件；本消息不替你总结 S，也不抄待办；以磁盘与 `references/protocol.md` 为准。
【本轮任务】
- 逐条回应 S 的条目：<列出本轮必须回应的条目编号；若全部，写“全部待办条目”；可附 D 已核对的球权/未决点，不替 S 或 E 下技术结论>。
- 先改文件再回帖：在对应条目下原地写 `> (R<n>)[Executor->Supervisor] E<n>.x` 的引用块（四元组齐全、结论用「成立/部分成立/不成立/未决」），或新开 `### E<n>.x`；不改旧轮、不改 S 的块、不动待办栅栏。
- 四种改动写法以 E 手册 §3 为准；没改动必须 `未改动，理由：…；阻塞：…`，且确实属于三类阻塞之一。
- 若 S 本轮零新条目零改动并建议早停：按 D 的单独通知再写接受记录（见 §2.4），不要抢写。
【边界】只改受控文件与讨论文档允许区域；不联系用户/Codex，不调用 peer_*，不创建其他代理、不自行派生；用户问题只回 D。
【用户补充（原话，若有）】
<USER-WORDS>
【完成后回 D】一条事实汇总：改了哪些文件与行号、跑了什么→产物、回应了哪些条目、仍阻塞/未决事项；不要只写“已处理”。
```

### 2.3 E 打回补齐 / 用户回答回传

- **机械门/格式/四元组打回**（同一轮、同一 E、原轮补，不换人、不重写整轮）：

```text
<§1.4 固定抬头>
【本轮 = R<n> 的补正，不换轮、不重做已完成工作】
【机械门结果】<逐条贴违规编号与原文；或“信封/文件清单缺项”>
【只补这些】<例如：在 S1.1 条目下补 E2.1 回帖的 `**结论**`；把改动归属改成 `改了 <文件:行号>`；未改动补 `阻塞：…`；不重写其他正确内容>
【完成后】先核磁盘现状再只补缺项，回 D 实际改动/未改动与结果；这是同轮第 <k>/5 次补正，仍不过 D 按协议报用户。
```

- **用户回答/裁决回传**：用 `send_message` 发原文，不总结、不代选：

```text
<§1.4 固定抬头>
【轮次】<ROUND>（原问题继续，不新开无关轮）
【用户回答（原话/选择，逐字）】
<USER-WORDS>
【要求】按 E 手册与协议继续你这一棒：需要回应/改文件就按原轮格式回帖；若还有其他未决问题，回 D；不要把用户回答改写成你的推荐。
```

### 2.4 早停接受确认（仅在全部前置满足后发）

D 先自行确认：S 本轮零新条目零改动；`derive_pending` 无打开条目；S 回信验证摘要至少三项；机械门通过。然后发：

```text
<§1.4 固定抬头>
【当前 R<n> 早停确认】D 已验收 S 回信与机械门：S 本轮零新条目、零改动；待办为空；验证摘要 ≥3 项；当前版本 <VERSION-ID>。
【请你核】读 <DOC> 最新讨论与待办、S 回信已落盘的验证摘要（<路径>）；确认没有未回应的条目/文件改动/待验证事项。
【若确认】只在讨论区**末尾**追加（不改其他任何内容）：
> (R<n>)[Executor] 接受，无异议
然后回 D“已写接受 + 文件路径/哈希”；若发现仍有未决点，不要写接受，把具体点回 D（D 不替你接受）。
```

**兼任时**不发本消息：D 本人按 Executor 身份读最新讨论/回信/待办，自审机械门并贴命令、退出码与输出入台账，确认无未决点后只在讨论区末尾写 `> (Rn)[Executor] 接受，无异议`，再切回 Assistant 身份验收早停三条件与接受记录。不得因兼任省略接受记录、验证摘要或门输出。

## 3. D → Codex 侧 Supervisor（S，默认路线）

> **本节只适用默认 Codex 路线。** 仅当出现明确 Codex 额度耗尽证据时，D 按 `references/protocol.md` §0.3 做中途安全确认/冻结交接后改用 §5.5 的本地补位模板；本地补位不用本节 ESD 信封、HELLO、`peer_*`、四核。
>
> 一个讨论文档固定一个 S **通道线程**：HELLO 一次，此后所有轮次/返工/GATE-FIX/U 追问都用同一 `thread_id`（**通道线程 ≠ 原生 Codex 会话**；原生会话连续性按 `references/codex-channel.md` §1.1 以 `native_session_id` 核验）。S 的配对表述统一为「DSH 侧 Executor + 你（Codex 侧 Supervisor）」；**不要出现“D 本人就是 Executor”“标准/兼任”**。正文槽只给任务、路径、先读、轮次、格式、边界、用户原话，**不抄待办、不总结历史、不透露 E 身份/模型信息**。

### 3.1 首次建 S 线程：HELLO（`peer_ask`，不论文档是否已有初稿）

```text
[ESD-REQUEST] <REQUEST-ID> Supervisor HELLO
REQUEST-ID: <REQUEST-ID>
ROLE: Supervisor
REQUEST-KIND: HELLO
TASK-ID: <TASK-ID>
DOCUMENT: <DOC>
ROUND: none
REPLY-TO: none
INPUT-VERSION: none
INPUT-FILES: none
[END-ESD-REQUEST]

你是 Codex 侧 Supervisor。这是建线程握手，不是正式复核，不修改任何文件。
请先完整读取：<SKILL>/references/codex-channel.md、<SKILL>/references/protocol.md、<SKILL>/references/deliverable-requirements.md、<SKILL>/references/roles/supervisor.md。
读完只回一条完整 ESD-REPLY（按 references/codex-channel.md §3 信封格式：REQUEST-ID、ROLE、TASK-ID、ROUND、REPLY-TO、STATUS: READY、版本与输出字段；HELLO 的 TASK-ID 与请求相同、ROUND 为 none、REPLY-TO 等于请求的 REQUEST-ID），确认角色、任务号与请求号；不要执行复核，不要联系用户或其他 Assistant，不要调用 peer_*，不要创建其他代理。
```

`peer_ask` 参数：`harness: "codex-desktop"`、`model: "gpt-6.1-sol"`、`reasoning_effort: "high"`、`context={cwd:"<WORKDIR>"}`；**不传 `context.resume`/`resumeSessionId`**；**不实际以正式任务测试**。HELLO 前先按 `references/codex-desktop-smoke.md` 做只读预检，不得自动改用 headless `codex`；`codex-desktop` 不可用/启动失败/helper/代理/重载异常按通道手册 §0.4 留证停报。记录请求及返回字段；实际值无独立证据时记未知并继续，明确拒绝或可靠证据显示不符则停报。HELLO 返回 `role:error`/`thread.lastError` 原文含 `references/protocol.md` §0.3 的明确 Codex 额度耗尽证据时，记 `QUOTA-EXHAUSTED` 并直接用 §5.5 起本地补位（不按 §6.4 重建）；超时/空/仅有 429/限流/一般 adapter-failed/未知不切，按下述超时定位处理。HELLO 超时先按通道手册 §1 用 `peer_thread list/get` 找标题中 `<REQUEST-ID>` 的线程；`peer_thread list` 最多 200 条且按创建时间倒序截断，**未命中不证明线程不存在，不得据此换号重 HELLO、重建或重投**，只能停手留台账报用户；仅在用户裁决且满足 §6.4 条件、通过 §6.4 重建安全核验后才按 §6.4 处理（安全四项；不是 §6.2 四核全过，不要求原生会话连续性成立）。**HELLO 回信到达即核 READY 硬门**：`reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`；通过后记 `thread_id` 与该值 `native_session_id` 基线（按通道手册 §1.1）；缺失或不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN`，该线程不得投入工作。

### 3.2 首轮 R1：`REVIEW`（默认 Codex 路线）

> 若已按 `references/protocol.md` §0.3 判定 Codex 明确额度耗尽并改本地补位，用 §5.5.1 的本地 Supervisor R1 模板：不套本段 ESD-HEAD/HELLO/`peer_*`，但讨论块编号、四元组、版本、机械门与独立复核职责不变。

```text
<§1.1 HEAD：ROLE=Supervisor，KIND=REVIEW，ROUND=R1，REPLY-TO=none>

你是 Codex 侧 Supervisor（S）。这是 <TASK-ID> 的首轮正式复核 R1。配对：DSH 侧 Executor + 你（Codex 侧 Supervisor）。
【工作目录/技能根】<WORKDIR> / <SKILL>。
【先读】<SKILL>/references/codex-channel.md、<SKILL>/references/protocol.md、<SKILL>/references/deliverable-requirements.md、<SKILL>/references/roles/supervisor.md、<SKILL>/RULES.md；完整读 <DOC>（模式 B：<DELIV> 与 <DOC> 现状）、<受控文件清单>，以及 E 的初稿与运行证据。
【任务目标与验收】<用 1–3 句给事实边界：交付物/格式/用户硬要求；不替 E 总结，不暗示“哪里有问题”；不把待办贴来>。
【用户原话（逐字，不得改写）】
<USER-WORDS>
【受控集与版本】见信封 INPUT-VERSION/INPUT-FILES；工作期间只改受控文件；新落盘文件（模式 B 的 `<DOC>`）列入 OUTPUT-FILES。若读到版本与信封不符，按通道手册 §4.3 回 BLOCKED/VERSION-MISMATCH，不改文件。
【R1 必须做】
- 模式 A：正文与 `<!-- ═══ 正文结束 ═══ -->` 栅栏已在 <DOC>；在栅栏后另起 `## (R1)[Supervisor]` 追加讨论区首块（条目 `### S1.x`，标题下直接写 `异议/依据/改动` 三字段；首块不写结论，也不要在首块下加 `> (R1)[Supervisor] S1.x` 引用行，否则会被判 V11/V1）。不要改正文结束栅栏，不手写待办块（D 维护）。
- 模式 B：先产出 `<DOC>`（`<交付物名>.review.md`）：顶部放待办占位（`<!-- ▼ 待办视图…▼ -->` … `<!-- ▲ 待办视图结束 ▲ -->` 两行标记即可，D 会替换）+ 任务/交付物/模式 B 声明 + `## (R1)[Supervisor]` 与首块；正文在 `<DELIV>`，review 中引用 `.tex` 行号/章节；产出后按实测填 OUTPUT-FILES/OUTPUT-VERSION。
- 按 S 手册 §2 八类必查，先动手：能改的正文/交付物/代码/脚本直接改并在块内登记 `改了 <文件:行号>…`；能跑的自己跑并写 `跑了 <命令> → <产物>`；确实不能跑/改才写三类阻塞之一。不伪造运行。
- 不改 `(R0)` 前历史、不写台账/回信进文档、不联系用户、不调用 peer_*、不派生代理。
【回信】最终只回一条 `ESD-REPLY`（同请求号；STATUS= DONE 或 BLOCKED/NEED-INPUT；INPUT-VERSION=收到的<VERSION-ID>；OUTPUT-VERSION/OUTPUT-FILES=写完后实测）；正文给验证摘要（至少三项：查了什么/跑了什么/结果）、新增/关闭条目、待 E 回应点；有用户问题用提问卡并置 NEED-INPUT。
```

### 3.3 后续轮次交接（`REVIEW`，R2+）

E 已对 S 上轮条目回帖并落盘后，D 刷新待办、重算版本；`.bodyhash` 仅在协议允许时重置（开放条目尚未关闭则记“待重登记”，待 V3 消失后按 `references/protocol.md` §8.2 重置），再发：

```text
<§1.1 HEAD：ROLE=Supervisor，KIND=REVIEW，ROUND=R<n>，REPLY-TO=none>

你是 Codex 侧 Supervisor（S）。这是 <TASK-ID> 的 R<n> 复核（同一文档、同一固定 S 线程）。配对：DSH 侧 Executor + 你（Codex 侧 Supervisor）。
【工作目录/技能根】<WORKDIR> / <SKILL>。
【先读】按 supervisor 手册读当前 <DOC>（模式 B：<DELIV> 与 <DOC>）全文、S 上轮块、E 本轮新写块与改动后的文件/运行证据；核对信封 INPUT-VERSION/INPUT-FILES；不依赖 D 的摘要或待办，不抄历史。
【本轮要求】
- 独立复核 E 的回应与改动（看磁盘/代码/数据/实际运行证据，不只看文字）；对未关闭条目：能直接改/跑就动手并登记；需要 E 再改的写清条目与依据；成立的按四元组/协议关闭（自提自关规则仍适用）。
- 若你认为可早停：本轮零新条目、零文件改动；在回信正文给出至少三项验证摘要（实际检查了什么/运行了什么/结果）；确保按待办无打开条目。早停只是你的建议，最终由 D 验门并请 E 写接受记录。
- 仍按 append-only 原地回帖（`> (R<n>)[Supervisor] S<n>.x`）或新开 `### S<n>.x`；不改历史轮、不动待办、不联系用户/其他 Assistant、不调用 peer_*、不派生。
【用户补充（原话，若有；没有整段省略）】
<USER-WORDS>
【回信】一条同号 `ESD-REPLY`，STATUS/DONE 等字段按通道手册；正文：本轮新增/关闭/仍开放条目，验证摘要≥3项（若早停必须），给 E 的待回应点；若读版本不符/无法完成回 BLOCKED/NEED-INPUT。
```

### 3.4 用户回答/裁决回传、实质返工与额外提醒

- **用户回答继续**（S 曾 NEED-INPUT）：D 把用户原话原样发出，**同轮号**、`REPLY-TO=原阻塞请求号`、新 `REQUEST-ID`；正文开头写“这是对 <原请求号> 的继续，不是新轮”：

```text
<§1.1 HEAD：ROLE=Supervisor，KIND=REVIEW，ROUND=<原 ROUND>，REPLY-TO=<阻塞请求号>>

你是 Codex 侧 Supervisor（S）。继续 <TASK-ID> 的 <ROUND>（同一固定线程）。配对：DSH 侧 Executor + 你（Codex 侧 Supervisor）。
【用户回答（原话/选择，逐字；用户跳过如实写）】
<USER-WORDS>
【先读】<DOC>（模式 B：<DELIV>）、你上次请求与 D 归档的回信、当前受控文件；核对 INPUT-VERSION/INPUT-FILES。
【本轮】按用户回答继续未完成的复核/改动/条目（不重做已验收工作）；改文件则按四元组登记；回一条同号 ESD-REPLY，给验证摘要与仍待 E 回应点。不要联系用户、不要调用 peer_*。
```

- **新建议/实质返工**（用户要求或 S/E 提出实质改动）：作为一个新的 `REVIEW` 轮（新 `<ROUND>`，或用户 `U<n>` 触发的 R 轮，轮次账继续累计），用 §3.3 骨架；正文槽首段写事实范围“这是返工复审：用户要求/新证据是 <事实/原话>；先读当前文件与既有块，不照抄旧稿；需要新条目、按正常四元组开/回、重新验证；不假定旧结论仍成立”，**不要**写“按我刚才说的改”或暗示结论。到 `max_round` 先按 §5.2 报告用户，不擅自加轮。
- **额外提醒**（可选、必须非指示性且不改结论）：只在 §3.2/3.3 正文末尾加一行事实边界，例如“注意：<受控文件清单/路径/输出目录> 以本信为准；磁盘有 <新文件> 属本轮受控集”。**不塞**“记得通过”“只要小改”等暗示；若提醒改变任务范围，必须作为用户补充原话并重算版本。

### 3.5 Supervisor 的 `GATE-FIX`：机械门/信封/版本对账（默认 Codex 路线、同一线程、原轮、新请求号）

> 本地补位路线不使用 `GATE-FIX` 或本段 ESD 信封：D 按 `references/protocol.md` §0.3 与 §5.5 用 `send_message` 向原本地 S 实例派活，以实例/消息可读证据和版本/磁盘核验为准，不套四核。

触发：V1/V2/V4/V6/V7/V8/V9/V10/V11 等结构问题；回信缺失/多封/字段不全；`INPUT-VERSION`/输出哈希与实测不符；或超时后磁盘已变但无回信（`PARTIAL-WORK`）。**D 只对 Supervisor 使用 `GATE-FIX`；Scribe 的补正/复送/版本对账一律用 `SCRIBE-RECHECK`（§4.3），不用 `GATE-FIX`。** **触发不等于可以直接发送**：发 `GATE-FIX` 前必须先按 `references/codex-channel.md` §6.2 过四核（原生终态、无在途写入、版本、写权）；任一未明只续读，不能新发或重发。`PARTIAL-WORK` 或其他已变更状态按该手册 §6.2“已变更状态的冻结”处理：先确认终态、无在途并**本地核明变更归属**；归属不明/越权/并发/无法解释的差异即停止；归属明确则**冻结当前实测版本为新补正输入，旧 `INPUT-VERSION` 签失效**，以冻结版本重过四核，全过才可发新号 `GATE-FIX`（`REPLY-TO` 原请求，附旧/新版本作对照，要求按冻结版本对账）。**不重做已完成工作**：

```text
<§1.1 HEAD：ROLE=Supervisor，KIND=GATE-FIX，ROUND=<原 ROUND>，REPLY-TO=<被补正的请求号>>

这是对 <被补正请求号> 的补正，不是新轮；同一固定 S 线程。配对：DSH 侧 Executor + 你（Codex 侧 Supervisor）。
【D 实测/机械门结果】
- 已落盘/已读到的现状：<当前 VERSION-ID 与逐文件哈希；已有块编号/改动范围；缺失或违规项原文>
- 请求时版本：<原 INPUT-VERSION>；<若有> 你原回信 OUTPUT-VERSION：<...>。若磁盘已变，本请求 HEAD 的 `INPUT-VERSION`/`INPUT-FILES` 已是冻结后的当前实测；旧签失效，原值仅作历史对照；已在台账记旧/新版本、差异与归属证据。
【只补这些】
1) <逐条：把违规项/缺失的回信字段/需对账的文件与差异列清楚；例如“回信缺 TASK-ID”“OUTPUT-FILES 漏 <DOC>”“V1/V11 原文如下”“磁盘版本与请求不符，先说明是否基于旧版编辑/冻结前如何写入”>。
2) 先核对磁盘现状与你自己已写的块/已做过的工作：已做过的不重复改、不重复追加；只补齐/改正列出的项；若文件被你此前的操作改过，明确报告顺序与当前值；若对归属/冻结版本有异议，回 BLOCKED 并给证据，不静默改写。
3) 完成后仍只回**一条**针对本 GATE-FIX 请求号的 ESD-REPLY（REPLY-TO 为本请求），`OUTPUT-VERSION`/`OUTPUT-FILES` 为当前实测；若无法对账回 BLOCKED 并在正文写差异。
【用户原话（若本次补正涉及用户裁决，逐字；否则省略）】
<USER-WORDS>
```

### 3.6 首轮前的版本冲突或消息异常（不另造模板）

- 正式请求发出后等待：`peer_wait {thread_id, after: <游标>, wait_seconds: <=300}`；首游标 = 请求消息 `message.seq + 1`；此后原样存回 `next_cursor`；空返回不改。没有回信时**不重发**，过 `reply_budget_seconds`（默认 3600）仍挂起就停报用户。
- 回信版本/字段问题按通道手册 §7 处理：缺回信不等于无终态，先按通道手册 §6.2① 核原生终态并区分“回合终态证据”与“业务验收合格”；需要重问时，Supervisor 用 §3.5 `GATE-FIX`，Scribe 用 `SCRIBE-RECHECK`（先按通道手册 §6.2 过四核，任一未明只续读；磁盘已变先冻结当前实测版本并核明归属，归属不明即停止）。HELLO 的 `peer_thread list` 未命中不计为重建条件。线程 `failed/closed`、连续三次传输错误或原生会话标识缺失/改变时，须获用户明确裁决并按通道手册 §6.4 做重建安全核验（旧回合终态、无在途写入、版本、写权；**不是 §6.2 四核全过，不要求原生会话连续性成立**；四项全过才重建，旧回信永不验收）；重建后首个 `REVIEW` 正文附当前真实版本、已有块范围与已落盘改动，要求从磁盘现状续作。**若 `role:error.text`/`thread.lastError` 或工具错误原文是明确的 Codex 额度耗尽证据**，不走本段补正/§6.4 重建：按 `references/protocol.md` §0.3 做中途安全确认（旧回合原生终态、无在途写入、版本、写权）与冻结交接，旧线程记 `QUOTA-HANDED-OVER`（不再 `peer_send`、不回切、不按 §6.4），改走 §5.5 本地补位；旧回信永不验收。仅有 429/限流/超时/空 wait/一般 adapter-failed/未知不是额度证据。

## 4. 誊写监督（Codex 侧 Scribe，默认路线）

> **本节只适用默认 Codex Scribe。** 仅当 Codex 明确额度耗尽时，按 `references/protocol.md` §0.3 与 §5.5.3，每个 F 由 D 用 `subagent` 新建本地只读 Scribe；本地补位不用 HELLO、`peer_*`、四核或 ESD 信封。
>
> 每次正文誊写（每个 `(F<n>)` 周期）**新建**一个 Scribe 线程，不复用 S、不复用上个 F 的 Scribe。同一 F 周期内的首送与复送复用该线程。先 HELLO，READY 后才送 `SCRIBE-REVIEW`；**每次 `peer_send`（`SCRIBE-REVIEW`/`SCRIBE-RECHECK`）前 D 同样须按 `references/codex-channel.md` §6.2 过四核，任一未明只续读、不发送**。**Scribe 的补正、复送、版本对账一律用 `SCRIBE-RECHECK`，不用 `GATE-FIX`**；若磁盘已变，先按 §6.2 冻结并核明归属（Scribe 只读，磁盘非合法归属的变更即停止），归属不明不发送。**不给 S 的结论、不给整改清单、不说“应该通过”**；只给身份/先读/文件/格式/边界/用户原话。

### 4.1 建 Scribe 线程：HELLO（`peer_ask`，新线程）

```text
[ESD-REQUEST] <REQUEST-ID> Scribe HELLO
REQUEST-ID: <REQUEST-ID>
ROLE: Scribe
REQUEST-KIND: HELLO
TASK-ID: <TASK-ID>
DOCUMENT: <DOC>
ROUND: none
REPLY-TO: none
INPUT-VERSION: none
INPUT-FILES: none
[END-ESD-REQUEST]

你是 Codex 侧誊写监督（Scribe）。这是建线程握手，不是送检，不修改任何文件。
请先完整读取：<SKILL>/references/codex-channel.md、<SKILL>/references/protocol.md、<SKILL>/references/deliverable-requirements.md、<SKILL>/references/roles/scribe.md。
读完只回一条完整 ESD-REPLY（按 references/codex-channel.md §3 信封格式：REQUEST-ID、ROLE、TASK-ID、ROUND、REPLY-TO、STATUS: READY、版本与输出字段；HELLO 的 TASK-ID 与请求相同、ROUND 为 none、REPLY-TO 等于请求的 REQUEST-ID），确认角色、任务号与请求号；不要执行复核，不要联系用户或其他 Assistant，不要调用 peer_*，不要创建其他代理。
```

`peer_ask` 参数：`harness: "codex-desktop"`、`model: "gpt-6.1-sol"`、`reasoning_effort: "high"`、`context={cwd:"<WORKDIR>"}`；**不传 `context.resume`/`resumeSessionId`**；**不实际以正式任务测试**。HELLO 前先按 `references/codex-desktop-smoke.md` 做只读预检，不得自动改用 headless `codex`；`codex-desktop` 不可用/启动失败/helper/代理/重载异常按通道手册 §0.4 留证停报。记录请求及返回字段；实际值无独立证据时记未知并继续，明确拒绝或可靠证据显示不符则停报。HELLO 返回 `role:error`/`thread.lastError` 原文含 `references/protocol.md` §0.3 的明确 Codex 额度耗尽证据时，记 `QUOTA-EXHAUSTED` 并改用 §5.5.3 每 F 新建本地只读 Scribe（不按 §6.4 重建）。**HELLO 回信到达即核 READY 硬门**：`reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`；通过后按通道手册 §1.1 记 `native_session_id` 基线；缺失或不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 停报，按 §1.1 处理。`SCRIBE-REVIEW`/`SCRIBE-RECHECK` 每回合终态后及每次 `peer_send` 前，同样按 §1.1 核 `assistant.meta.sessionId` 与 `thread.remoteSessionId` 等于基线。

### 4.2 首次送检：`SCRIBE-REVIEW`（默认 Codex 新线程，F<n> 首送；本地补位见 §5.5.3）

D 完成誊写后，**重新**用 `version_id.ps1` 算受控文件集（模式 A 至少 `<DOC>`；模式 B 为 `<DELIV>` 与 `<DOC>`；必要时附证据/脚本清单），写请求、**按 `references/codex-channel.md` §6.2 过四核后**发 `peer_send`：

```text
<§1.1 HEAD：ROLE=Scribe，KIND=SCRIBE-REVIEW，ROUND=F<n>，REPLY-TO=none>

你是 Codex 侧誊写监督（Scribe）。这是任务 <TASK-ID> 的第 <n> 次正文誊写送检（F<n>）；你只读复核，不改任何文件、不写讨论区、不写 F 块。
【工作目录/技能根】<WORKDIR> / <SKILL>。
【先读】<SKILL>/references/roles/scribe.md、<SKILL>/references/deliverable-requirements.md、<SKILL>/references/protocol.md 中誊写/检查章节、<SKILL>/references/codex-channel.md；通读 <DOC> 全文（模式 B：<DELIV> 全文 + <DOC> 全文；<可选：相关证据文件清单>）。
【任务与交付要求】<1–3 句事实：交付物类型、目标读者/格式硬要求（如 KaTeX、`.tex` 可编译）、用户口径；不总结 S 的复核结果，不说哪里已改好/还有问题，不附任何整改清单，不替 D 预设“通过”>。
【用户原话（与誊写相关的原始要求，逐字；没有则写“见文件，无新增”）】
<USER-WORDS>
【受控集与版本】见信封 INPUT-VERSION/INPUT-FILES；你只读。先核对 INPUT-VERSION 与逐文件哈希；若与磁盘不符，不动任何文件，回 `STATUS: BLOCKED` 并在正文写 `VERSION-MISMATCH`（请求值/实测值/缺失或多余文件）。结束时再核一次当前版本，若期间被改动而与你读到的不符，写 `VERSION-CONFLICT` 回 BLOCKED。
【复核方式】按 scribe 手册每轮重读全文，不凭印象；逐项检查七类：结论开篇、物理语言、口径一致、忘掉错误（最终稿不留错误更正过程）、保留客观事实（数据/误差/图表/贡献）、结构完整、不越界（不改文件/不写讨论/不替 D 写正文）。只把意见写在给 D 的回信正文里：`P1 | 位置：<行号或章节> | 问题：<一句话> | 期望：<改成什么样>`；实质问题标 `（实质）`；不改文件、不写 `(F<n>)`。无意见时**正文只原样写**：`无意见，誊写通过`（可加“已通读全文/版本已核”事实句，但不得加新意见或条件）。
【回信】一条同号 `ESD-REPLY`：STATUS=DONE（有 P 行或无意见）；INPUT-VERSION=请求值；OUTPUT-VERSION/OUTPUT-FILES=结束实测（只读应与输入相同）；正文= P 行列表或原样通过句；需用户裁决的写 NEED-INPUT，环境/版本问题写 BLOCKED。不联系用户/其他 Assistant，不调用 peer_*，不创建代理。
```

### 4.3 后续复送：`SCRIBE-RECHECK`（默认 Codex 路线同 F、同 Scribe 线程、新请求号；本地补位见 §5.5.3）

D 按 P 行修改（实质问题退回原组，不自行压下）后，重算版本，**按 `references/codex-channel.md` §6.2 过四核后**再发：

```text
<§1.1 HEAD：ROLE=Scribe，KIND=SCRIBE-RECHECK，ROUND=F<n>，REPLY-TO=<上次送检请求号>>

这是 F<n> 的第 <k> 次复送（同一 Scribe 线程，续接 <上次送检请求号>）；请重新通读当前全文，不沿用上轮印象。只读，不改文件、不写讨论区。
【工作目录/技能根】<WORKDIR> / <SKILL>。
【先读】按 scribe 手册重读 <DOC> 全文（模式 B：<DELIV> 全文 + <DOC> 全文；<相关证据>）；核对信封 INPUT-VERSION/INPUT-FILES 与当前磁盘。
【本轮要求】
- 逐条复看上一轮你提过的每个 P 是否已在当前稿解决；再按七类完整复查全文，找新问题/回归，不只盯旧 P。
- 仍按 `P<序号> | 位置：… | 问题：… | 期望：…` 只在回信正文给意见（实质标 `（实质）`）；若全部解决且无新意见，正文原样写 `无意见，誊写通过`（不得附加新条件/保留旧意见）；仍不通过则继续列 P，并说明哪些旧 P 未解决/哪些已解决（不贴修改过程进正文）。
- 同一 P 最多 5 轮、总送检轮数上限见 references/models.template.yaml `scribe_max_round`；不改变用户口径/客观事实来“求通过”；需要用户裁决写 NEED-INPUT。
【用户原话（若有新增/裁决，逐字；否则省略）】
<USER-WORDS>
【回信】一条同号 ESD-REPLY；字段同通道手册；正文 P 行或原样通过句。
```

### 4.4 通过之后（不是发给 Scribe 的消息）

1. D 确认正文为原样「无意见，誊写通过」且版本/通知过；写 F 块（`references/roles/assistant.md` §7 第 7 步），重登记 `.bodyhash`、最终双门、`version_id.ps1` 出最终逐文件哈希/VERSION-ID。
2. 交付给用户：最终稿/文件、核心结论、验证与哈希摘要、未解决/未执行限制；不把内部信封/讨论全文当正文。
3. 交付后 `(U<n>)` 追问若需再改：复用原 S 线程与 E；新 F 周期必须另建新 Scribe（从 §4.1 重来），旧 F 不删、新 F 追加。

## 5. 特殊情形

### 5.1 用户提问/阻塞（S 或 E 的提问卡）

- D 收到 `NEED-INPUT`/`BLOCKED`、本地补位角色最终回复中的提问/阻塞，或 E 的文本提问卡：归档并停在该轮，不推进；向用户提问（一 Q 一决策、2–4 选项、推荐首项）并记录；用户回答后**原话**回传原角色/原实例（默认 Codex 路线回原线程，本地补位回原本地实例，E 回原 E）。
- S 侧回传用 §3.4 第一块（`REVIEW`、同 ROUND、`REPLY-TO=<阻塞请求>`）；E 侧用 §2.3 第二块；不代答、不跳过。Codex 回 `BLOCKED` 若属环境（不能运行/无审批/无权限），记环境阻塞，不伪造它跑过；证据不足不得当“通过”。

### 5.2 到轮次上限（`max_round`，默认 5）或打回上限（同轮/同条目 5 次）

停止派新轮/继续打回，向用户报告：当前 `ROUND`、未关闭条目与双方理由、当前文件/版本/哈希、已跑与未跑验证、下一步选项（继续加轮/接受某版/终止）；由用户裁决并原话记录。不自行宣布收敛、不交付未收敛稿；用户选择继续则新开轮次并留台账，`max_round` 覆盖写清。

### 5.3 派生任务/新文档

- **新文档/独立任务**：按新任务重新建组——新 E（标准）或 D 兼任；默认 Codex 路线新 S 线程（新 HELLO），若依 `references/protocol.md` §0.3 额度耗尽则用新本地补位 S 实例；新旁车 `.esd`；不继承旧线程/游标/待办；派活写清任务号、路径、与旧任务边界。
- **原文档内派生修订**：默认 Codex 路线沿用原 S 线程与原 E，本地补位沿用原本地 S 实例与原 E；先读台账和当前版本；用 §3.2/§3.3 或新轮 `REVIEW`（本地补位用 §5.5 模板与 `send_message`），正文写清派生来源、交付物路径、与旧内容边界；重新验门/版本；若需新结论/新 F，走正常誊写与新 Scribe（本地补位每 F 新建本地只读 Scribe）。

### 5.4 交付后追问（`(U<n>)`）

默认 Codex 路线复用原 S 线程与原 E；本地补位路线复用原本地 S 实例与原 E。先按协议 §9 在 `<DOC>` 追加 `## (U<n>)[User]`（用户原话）并用 `> (U<n>)[Supervisor/Executor->Supervisor]` 记录角色回复（不占 R、不进待办）；给 S 用 §3.3 骨架但 `ROUND=U<n>`、正文引用 U 原话与当前版本（本地补位用 `send_message` 发原本地实例，不套 ESD 信封/四核）；需要改正文/产物则重开相应 R 轮收敛、重走早停/E 接受/誊写；默认 Codex 路线按 §4.1 新开 Scribe（新 F），本地补位每 F 新建本地只读 Scribe；旧 F 不删，新 F 追加，重登记哈希并最终双门。只是解释性追问：可据交付物回答，仍核版本并记台账。

### 5.5 仅明确 Codex 额度耗尽：本地监督补位（起步/中途切换）

> **唯一触发**：`references/protocol.md` §0.3 定义的明确 Codex 无剩余额度证据（原始 `role:error.text`/`thread.lastError`/工具错误原文；记 thread_id、REQUEST-ID、seq、role、meta.code、原文、字段来源与时间）。仅凭 429、限流、timeout、空 wait、一般 adapter-failed、adapter unavailable、模型/档位不匹配或未知错误都**不能判断**额度耗尽，仍按原路线续读或停报，不启本地。**禁止**仅凭“Codex 不可用/超时/猜额度紧张”切换。本地补位由 D 直接发起（无需用户裁决）；中途切换前须独立完成安全四项。**两条路线不并发、不混用**：切本地后旧 Codex 线程记 `QUOTA-HANDED-OVER`，不再 `peer_send`、不复用、不按 §6.4 重建、不回切；旧回信永不验收。本地路线不套 `peer_*`、`thread_id`、`native_session_id`、四核、ESD-REQUEST/ESD-REPLY/HELLO；用 `subagent` 返回的实例名/描述、`list_agents` 可读状态、`send_message` 派活与实际终态消息/完成通知作证据。不可见的 provider/model/session/状态写“未知”，不编造。

#### 5.5.1 起步：HELLO 或首次角色返回明确额度耗尽证据（`QUOTA-EXHAUSTED`）

1. D 停止对该 Codex 角色的重试/重建，把证据记入台账 §2A，状态记 `QUOTA-EXHAUSTED`；仅请求回显缺失或一般失败不在此列。若 S 的 HELLO 即命中，直接进入本地 Supervisor；若只有 Scribe 的 HELLO 命中（S 复核已完成、D 已誊写），直接进入 §5.5.3 每个 F 新本地 Scribe。
2. D 用 `subagent` 起独立**本地补位 Supervisor**：显式 `provider: linkapi`、`model: gpt-6.1-terra`、`reasoning_effort: high`；不得由 D 自任；记录返回实例名/描述；创建失败或有可靠证据显示模型/档位不符即停报；实际值无法独立核实记未知，不冒称。任务提示（填槽）：

```text
【任务】<TASK-ID>；模式 <MODE>；讨论文档 <DOC>；<模式 B：交付物 <DELIV>；>工作目录 <WORKDIR>；技能根 <SKILL>
【你的角色】DSH 本地补位 Supervisor（S，仅因 Codex 明确额度耗尽由 D 以 subagent 起的独立复核者）。你不是 D，不是 Codex 角色；由 D 调度，只向 D 汇报，不联系用户/其他 Assistant，不再派生。
【路由】本地补位路线：不调用 peer_*，不使用 thread_id、native_session_id、四核、ESD-REQUEST/ESD-REPLY/HELLO。你经 D 的 send_message 收后续派活；每轮终态以你给 D 的一条最终回复/完成消息为准，实例身份以 D 实际可读的 subagent/list_agents 信息为准。不虚构 session/线程/模型字段。
【先读】<SKILL>/references/protocol.md（尤其 §0.3）、<SKILL>/references/roles/supervisor.md、<SKILL>/references/deliverable-requirements.md、<SKILL>/RULES.md；再读 <DOC>（模式 B：<DELIV> 与 <DOC>）与受控文件/运行证据。
【任务与边界】这是 <TASK-ID> 的首轮正式复核 R1（默认配置：DSH 侧 Executor + 你（Supervisor））。<1–3 句事实目标/交付要求，不提示答案>。
【用户原话（逐字，不得改写）】
<USER-WORDS>
【受控集与版本】工作目录 <WORKDIR>；当前版本 <VERSION-ID>；受控文件 <清单>；只改受控文件并登记；新落盘 review.md 等列入你回 D 的输出清单；版本不符回 D 报 BLOCKED/VERSION-MISMATCH，不改文件。
【R1 必须做】
- 模式 A：正文与 `<!-- ═══ 正文结束 ═══ -->` 栅栏已在 <DOC>；在栅栏后起 `## (R1)[Supervisor]` 追加讨论区首块（`### S1.x`，标题下直接写 `异议/依据/改动` 三字段；首块不写结论，也不在首块下加 `> (R1)[Supervisor] S1.x` 引用行）。不改栅栏、不手写待办块（D 维护）。
- 模式 B：先建 `<DOC>`（`<交付物名>.review.md`）：顶部放待办占位两行标记 + 任务/交付物/模式 B 声明 + `## (R1)[Supervisor]` 与首块；正文在 `<DELIV>`，引用 .tex 行号/章节。
- 按 supervisor 手册 §2 八类必查，能改/能跑直接动手并在块内登记 `改了 <文件:行号>…`/`跑了 <命令> → <产物>`；确实不能改/跑才写三类阻塞之一；不伪造。
- 独立复核：不替 D 自审；不改历史、不写台账/回信进文档、不联系用户、不派生、不调用 peer_*。
【回 D 的最终消息（一条）】身份/角色、REQUEST 对应（本派活消息编号）、实际版本 INPUT/OUTPUT 与逐文件哈希、改动/运行证据摘要（≥3 项：查了什么/跑了什么/结果）、新增/关闭/待 E 回应条目、STATUS（DONE/READY/BLOCKED/NEED-INPUT）；有提问卡按协议 §10.3。
```

3. 本地 Supervisor 的 R1 产出由 D 读磁盘、核版本/门/待办后登记；之后 E 仍按 §2 派活，下一轮给本地 S 用 §5.5.4 的 `send_message` 续接。若只有 Scribe 起步命中，D 按 §5.5.3 完成本 F；无需先起本地 S。

#### 5.5.2 中途切换：旧 Codex 回合已结束且安全四项全过，再隔离交接

1. **先判定证据**：只认 `references/protocol.md` §0.3 的明确额度耗尽原文；在旧线程 `peer_thread get` 读全量相关消息，记 `thread_id`/`REQUEST-ID`/`seq`/`role`/`meta.code`/原文/来源/时间到台账 §2A。一般错误不切，按原路线续读或停报。
2. **独立确认安全四项**（缺一或任一不明即停手报用户，不启本地）：① 旧回合原生终态——最终 `assistant` 消息（含不合规回信）或 `role:error`/`thread.failed`/`closed` 的持久记录；`role:error` 可作失败终态证据，无 sessionId 不影响；② 无在途写入——终态后无新消息，终态确认后与发送切换前两次受控文件 SHA-256/字节稳定（或宿主明确空闲证据）；`status:open`、单次哈希、超时/空 wait 不算；③ 版本——`version_id.ps1` 实测当前 `<VERSION-ID>`/逐文件哈希，台账记旧/新差异；④ 写权——唯一授权写者、旧回合已停止写入、无并发、Scribe 只读。四项全过后冻结当前版本与受控文件，记 `QUOTA-HANDED-OVER`；旧线程永不再 `peer_send`/复用/按 §6.4 重建，旧回信永不验收。
3. **按角色交接**：若旧角色是 Scribe，转 §5.5.3 起本地只读 Scribe，不起 Supervisor；若旧角色是 Supervisor，D 以 `subagent` 起本地 Supervisor（§5.5.1 提示，首段改为交接：旧 Codex 线程已 QUOTA-HANDED-OVER，旧回信永不验收；当前冻结版本 `<VERSION-ID>`、已有落盘块/改动、未决待办、尚未完成事项；先读磁盘现状，不重做已完成工作、不重复已写块）。记录实例名/描述/创建依据/实际可见模型档位。派活一律经 `send_message` 到该实例；D 以 `/esd` 台账记消息编号与终态回复。若旧 S 已写讨论块/改动，保留为历史，不重写。

#### 5.5.3 本地只读 Scribe（每个 `(F<n>)` 新建，首送与复送同 F 复用该实例）

D 完成誊写且默认/补位 S 复核收敛后，若 Scribe 阶段为本地补位（含 Scribe HELLO/回合返回明确额度耗尽证据），每个 F 用 `subagent` **新建**一个独立只读本地 Scribe（`provider: linkapi`、`model: gpt-6.1-terra`、`reasoning_effort: high`；不得由 D 自任或复用上 F 实例）。**若由默认 Codex Scribe 中途因额度耗尽切换**：D 先按 `references/protocol.md` §0.3 独立确认旧回合原生终态、无在途写入、版本、写权并冻结当前版本/受控文件，旧线程记 `QUOTA-HANDED-OVER`（不再 `peer_send`、不按 §6.4、旧回信永不验收）；任一安全项不明即停报，不启本地；只有安全四项全过才按本段新建本地 Scribe（同一 F），台账记 `QUOTA-EXHAUSTED`/`LOCAL-FALLBACK-ACTIVE`。送检提示（填槽）：

```text
【任务】<TASK-ID>；模式 <MODE>；讨论文档 <DOC>；<模式 B：交付物 <DELIV>；>工作目录 <WORKDIR>；技能根 <SKILL>；本次是第 <n> 次正文誊写送检（F<n>）。
【你的角色】DSH 本地补位誊写监督（Scribe，仅因 Codex 明确额度耗尽由 D 以 subagent 新建的独立只读复核者）。你只读：不改任何文件、不写讨论区、不写 F 块；只向 D 回最终消息，不联系用户/其他 Assistant、不派生。
【路由】本地补位路线：不调用 peer_*，不用 thread_id/native_session_id/四核/ESD-REPLY/HELLO；由 D 的 send_message 收派活与复送；实例身份/终态以 D 实际可读的 subagent/list_agents 信息与你给 D 的最终消息为准。
【先读】<SKILL>/references/roles/scribe.md、<SKILL>/references/deliverable-requirements.md、<SKILL>/references/protocol.md 誊写/检查章节；通读 <DOC> 全文（模式 B：<DELIV> 全文 + <DOC> 全文；<可选证据清单>）。
【任务与交付要求】<1–3 句事实：类型、读者/格式硬要求、用户口径；不附 S 的结论/整改清单，不暗示通过>。
【用户原话（与誊写相关，逐字；没有写“见文件，无新增”）】<USER-WORDS>
【版本】当前 <VERSION-ID> 与受控集 <清单>；先按磁盘核对，不符回 D 报 `VERSION-MISMATCH`，不改文件；结束再核一次，期间被改动报 `VERSION-CONFLICT`。
【复核方式】每轮重读全文；按 scribe 手册七类逐项检查；只在回 D 的最终消息里写意见：`P1 | 位置：<行号或章节> | 问题：<一句话> | 期望：<改成什么样>`；实质标 `（实质）`。无意见时正文只原样写：`无意见，誊写通过`（可附“已通读全文/版本已核”，不得加新意见/条件）。不改文件、不写 `(F<n>)`。
【回 D】一条最终消息：角色/实例、对应派活消息编号、STATUS（DONE/BLOCKED/NEED-INPUT）、INPUT/OUTPUT 版本与文件哈希、正文 P 行或原样通过句。需要用户裁决写 NEED-INPUT；环境/版本问题写 BLOCKED。
```

- **复送**：D 按 P 行修改（实质问题退回原角色组，不自行压下）后重算版本，用 `send_message` 发原本地 Scribe 实例（同 F），正文注明这是 F<n> 第 k 次复送、上次派活/最终消息编号、要求重读全文与逐条复查旧 P；不套 `SCRIBE-RECHECK` 信封。复送仍以该实例最终消息为终态；若实例不可找回或身份不可核，停止写入并按本节中断计数处理；三次异常前不换实例，三次后确认无在途写入与写权再换实例。
- **通过后**：D 确认原样句且版本/写入正常 → 写 F 块、重登记 `.bodyhash`、最终双门、最终哈希与交付；Scribe 回信/最终消息不进讨论。Scribe 回合出现任何越权写入即阻塞。

#### 5.5.4 本地续接、中断计数与三次换型

- **同一实例续接**：D 从台账读本地实例名/描述（`subagent` 返回），用 `list_agents` 核其可读状态，再用 `send_message` 发下一轮/补正/用户回答；保存实际消息编号与最终回复。不重建默认 Codex 线程，不套 `peer_wait`/四核/ESD 信封。
- **同轮中断**：视为门没过，D 把当前证据与未完成项通过 `send_message` 发回**同一**本地实例；累计连续异常中断（中断/无终态/超时/失联）达到 **3 次**且确认旧实例已停止写入、写权唯一后才换新本地实例；若无法确认则停报：D 起新 `subagent`（交接当前进度、版本、已写块、未完成事项），并将替换实例改配为 `provider: iop-model`、`model: glm-5.3`、`reasoning_effort: high`（模型确证不可选、档位确证不支持或创建失败时停报；实际生效值不可观察则记未知）。更换是临时的：除用户判上下文过载并要求弃用外，S 下一讨论轮或 Scribe 同一 F 的下一次复送先试原实例（新 F 须新建）；台账记连续计数、旧→新实例、换型、时间与原因。
- **停止条件**：存在在途写入或写权不可核实、磁盘出现非当前写者改动、创建失败、模型确证不可选或档位确证不支持、换型后仍失败 → 停报用户，不伪造完成、不并发、不静默回切旧 Codex 线程。
- **Scribe**：每个 F 新建，不复用上 F；同 F 复送用同实例，连续三次异常中断按本节换实例；普通复送仍用同一实例；只读，出现任何越权写入即停止并报 D。

## 6. 发信前自查（D 每次必过）

- [ ] **路由判定先于派活**：台账记监督路由状态（`CODEX-DEFAULT`/`QUOTA-EXHAUSTED`/`QUOTA-HANDED-OVER`/`LOCAL-FALLBACK-ACTIVE`/`LOCAL-SWITCH-GLM`/`ROUTE-STOPPED`）。默认 Codex 路线只在默认 `codex-desktop` 适配器 available 且通过 `references/codex-desktop-smoke.md` 只读预检后开始；HELLO `peer_ask` 固定 `harness: "codex-desktop"`、显式传 `gpt-6.1-sol`/`high`；**回信到达即核 READY 硬门：`reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`**。记录请求及返回字段；模型/档位实际值无独立证据时记未知并继续；可靠证据显示不符或明确拒绝时停报、不切本地、不算额度耗尽。`codex-desktop` 不可用/启动失败/helper/代理/重载异常按通道手册 §0.4 留证并做只读烟测，不自动改用 headless `codex`、不切本地、不判额度（不以 `peer_status` 的静态模型列表作为唯一准入依据）。**唯一本地补位触发是 `references/protocol.md` §0.3 明确 Codex 额度耗尽硬证据**（原始 `role:error.text`/`thread.lastError`/工具错误原文；台账记 thread_id、REQUEST-ID、seq、role、meta.code、原文、来源、时间）；仅有 429/限流/超时/空 wait/一般 adapter-failed/adapter unavailable/配置环境失败（`spawn EINVAL`、helper 缺失、代理或重载异常）/模型档位不符/未知都不是额度证据，不能据此切本地。
- [ ] **默认 Codex 路线**：E 用 DSH `send_message`（标准首次 `subagent`）；S/Scribe 用 `peer_*`，固定 `harness: "codex-desktop"`，HELLO `peer_ask` 显式 `model: gpt-6.1-sol`、`reasoning_effort: high`，不传 `context.resume`/`resumeSessionId`；**HELLO 回信到达即核完整 `ESD-REPLY` 信封（含 `TASK-ID`/`ROUND`/`REPLY-TO` 等必填字段；缺任一不得 `ACCEPTED`）与 `reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`**，通过后记 `native_session_id` 基线；记录请求和返回字段，模型/档位实际值无独立证据时记未知并继续，可靠证据显示不符或明确拒绝时停报。不得自动改用 headless `codex`；失败按通道手册 §0.4 留证。无依据的本地 S/Scribe 派活、旧路由、反向调度均禁止。**本地补位路线**：仅按 §5.5 用 `subagent` 起独立本地 S（`linkapi/gpt-6.1-terra/high`；不得 D 自任）与每 F 新建只读本地 Scribe，经 `send_message` 派活、最终回复 D；不用 `peer_*`/thread/native/四核/ESD 信封；记录 `subagent` 返回实例名/描述与 `list_agents` 可读状态、消息编号，不可见字段写未知。
- [ ] 七类信息齐：对象/角色；身份轮次/REQUEST-ID/REPLY-TO（本地补位用实例名/派活消息编号）；范围与先读；格式与交付/验收；权限边界；用户原话；版本与文件。缺项不发。
- [ ] 只填槽：不抄待办、不总结历史、不暗示答案；S 消息不透露 D 兼任 E 或配置；Scribe 消息不含 S 结论/整改清单/“应通过”。
- [ ] 用户原话逐字；用户跳过如实；未代答。
- [ ] **默认 Codex 路线版本与发送**：`version_id.ps1` 刚跑；受控集准确；请求原文已归档 `.esd/requests/`；台账 `PREPARED` 仅备稿（中断时按 `REQUEST-ID` 到原线程查证，已有消息即已发送、未明停手，不据 `PREPARED` 重投）；四核已过并留痕；发送前再核 `thread.remoteSessionId` 等于基线；`peer_send` 一次；游标记 `seq+1`；不重发。
- [ ] **默认 Codex 路线原生会话连续性**：HELLO 不传 `context.resume`/`resumeSessionId`，回信到达即核 `reply.meta.sessionId` 非空且等于 `thread.remoteSessionId` 才通过并记基线；终态后 `assistant.meta.sessionId` 与 `thread.remoteSessionId` 等于台账 `native_session_id` 基线，每次 `peer_send` 前 `thread.remoteSessionId` 仍等于基线（`references/codex-channel.md` §1.1）；缺失/不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 阻塞，不得验收该回信或原线程发下一棒；用户裁决后按 §6.4 重建安全核验（安全四项，不要求连续性成立）处理。**本地补位路线不套本项**：以实例/状态/消息可读证据核身份与终态。
- [ ] **路由切换/不混用**：中途切本地前已独立确认安全四项（旧回合原生终态、无在途写入、版本、写权），冻结当前版本，旧 Codex 线程记 `QUOTA-HANDED-OVER`（不再 `peer_send`/复用/§6.4/回切、旧回信永不验收）；任一不明停报，不启本地。默认 Codex 无额度证据永不切本地。本地同轮中断打回同一实例；累计连续三次异常后确认旧实例已停写且写权唯一（不明即停报）才换实例并改 `iop-model/glm-5.3/high`（模型确证不可选、档位确证不支持或创建失败时停报；实际生效值不可观察则记未知）；Scribe 每 F 新建只读。
- [ ] 串行：上一棒已验收，当前无未决请求/无在途消息；不并发 S 与 E，不并发默认与本地两路，不兼改正文（收敛前 D 不改正文/交付物）。
- [ ] 场景匹配：默认 Codex 路线 R1 由 S 开头；正常轮 `REVIEW`；Supervisor 的结构/版本缺口用 `GATE-FIX`（同轮，先过通道手册 §6.2 四核）；Scribe 补正/复送/版本对账只用 `SCRIBE-RECHECK`；`PARTIAL-WORK`/版本冲突先核终态、无在途与本地归属，冻结当前实测为新输入、旧签失效，归属不明停止；HELLO 的 list 未命中不算重建理由；原生会话连续性每回合/发信前核验，缺失/不一致阻塞，用户裁决后按 §6.4 重建安全核验处理。**本地补位路线**：R1/复审/补正均用 §5.5 模板与 `send_message`，无 HELLO/ESD/四核；Scribe 每 F 新建只读；三次异常换型按 §5.5.4；旧 Codex 线程永不续用。早停接受另发 E；F 首送新建 Scribe、复送同线程/同实例新号。
