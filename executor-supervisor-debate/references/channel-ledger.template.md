# ESD 讨论通道与监督路由台账（模板）

> 由 D 复制到 `<讨论文档>.esd/channel.md` 并逐项填写；这是 D 的私有恢复点与审计索引，不进入交付物正文，也不替代收尾后的 ESD 恢复点。示例值全部是占位符。

## 1. 任务信息

- TASK-ID：`<任务号>`
- 用户原话存档：`.esd/user-brief.md`（逐字，不截断）
- 讨论文档：`<工作目录相对路径>`
- 交付物：`<工作目录相对路径；模式 A 可与讨论文档同路径>`
- 模式：`A（md 同文件） | B（.tex 等独立 .review.md）`
- 配置：`标准（DSH E subagent + 独立 Supervisor） | 兼任（D 本人为 E + 独立 Supervisor）`
- 监督路由（初始/当前）：初始 `CODEX-DEFAULT`（默认）或 `QUOTA-EXHAUSTED`（HELLO 阶段即取得明确额度耗尽证据，走本地补位）；当前状态取 `CODEX-DEFAULT | QUOTA-EXHAUSTED | QUOTA-HANDED-OVER | LOCAL-FALLBACK-ACTIVE | LOCAL-SWITCH-GLM | ROUTE-STOPPED`，路由切换与证据见 §2A 和 §7。
- 技能根：`<本任务实际技能根>`
- 工作目录：`<本任务实际共享工作目录>`
- 创建时间：`<ISO 时间>`
- 当前状态：`筹备 | 讨论中 | 早停待确认 | 誊写中 | 誊写审查中 | 待交付 | 已交付 | 暂停 | 阻塞`

## 2. 线程登记（默认 Codex 路线）

| 角色 | harness | thread_id | native_session_id（HELLO 基线） | 请求 / 返回 model；实际 model | 请求 / 返回 effort；实际 effort | 建立请求 | 状态 | 用途/阶段 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Supervisor | `codex-desktop` | `<peer_ask 返回>` | `<HELLO 回信 reply.meta.sessionId；须非空且等于 thread.remoteSessionId>` | `<请求 gpt-6.1-sol；返回字段及其来源；实际值无独立证据则未知>` | `<请求 high；返回字段及其来源；实际值无独立证据则未知>` | `<HELLO REQUEST-ID>` | `READY` | 全讨论周期 |
| Scribe（F1） | `codex-desktop` | `<peer_ask 返回>` | `<同上>` | `<同上>` | `<同上>` | `<HELLO REQUEST-ID>` | `READY` | 第 1 次誊写审查 |
| Supervisor（重建？） | `codex-desktop` | `<仅通道手册 §6.4 且获准后；新 thread_id>` | `<新基线；须非空、等于新 thread.remoteSessionId 且不同于旧基线；记录旧→新 session id 与原因>` | `<同上>` | `<同上>` | `<HELLO REQUEST-ID>` | `READY` | 记录旧线程 REBUILT-OUT |

**原生会话基线**：默认 `harness: "codex-desktop"`（不得自动改用 headless `codex`）。HELLO 的 `peer_ask` **不传** `context.resume`/`resumeSessionId`，并**显式传 `model: gpt-6.1-sol`、`reasoning_effort: high`**；**HELLO 回信到达即核完整 `ESD-REPLY` 信封（含 `TASK-ID`/`ROUND`/`REPLY-TO` 等必填字段；缺任一不得 `ACCEPTED`）与 READY 硬门**：`reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`，通过后按 `references/codex-channel.md` §1.1 记 `native_session_id`，记入上表；缺失或不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN`，该线程不得投入工作，停手报用户（仅经用户裁决且按 §6.4 重建安全核验后才可重建）。记录请求 model/effort 与返回字段；回显不证明实际生效，模型/档位独立证据不足时记未知并继续（不替代 sessionId 硬门）；明确拒绝或有可靠证据不符时按 `references/protocol.md` §0.3 停报。每回合终态后及每次 `peer_send` 前按 §1.1 复核（旧线程续用/业务验收前置），结果记 §5；`role:error` 无 `sessionId`，不能作连续性证据（可作失败终态证据，但旧回信永不验收）。

**默认 harness 与失败证据**：`peer_status` 里 `codex-desktop.available`/`command`/`version` 必须可读；不可用、启动失败、helper/代理/重载异常按 `references/codex-desktop-smoke.md` 只读定位，保存 `harness`、`command`/`version`、原始错误、`meta.code`、`thread_id`、`thread.remoteSessionId`、`lastError`、请求号、时间及失败分类（配置/环境、传输、模型档位、额度、未知），按 `references/codex-channel.md` §0.4 停报；**不自动改用 headless `codex`、不切本地、不判额度**。rollout 出现或含 READY 字样不等于回信/READY 通过；仅接受当前 `thread_id` 的 peer 返回并经硬门，rollout 只能作失败诊断旁证。字段记入 §7 或 `.esd/route/`；重建必须新 session 且不同于旧基线。

**Codex 额度耗尽不适用上段的“重建”：** 明确额度耗尽证据成立时按 `references/protocol.md` §0.3 起步（`QUOTA-EXHAUSTED`）或中途切换（旧线程 `QUOTA-HANDED-OVER`）走 §2A 本地补位；不新建 Codex 线程、不按 §6.4 重建。额度证据必须来自原始错误文本、不得由 `adapter-failed`/`timeout`/仅有 429/限流/空 wait 推出。

DSH 侧 Executor（标准时）：`agent 名称/描述 = <...>`，创建时间 `<...>`，来源 `<subagent 工具返回>`；兼任时写“D 本人”。本表只登记默认 Codex 通道的线程；本地补位实例登记在 §2A。

## 2A. 监督路由、额度证据与本地补位实例

**唯一允许切本地的路由条件**：`references/protocol.md` §0.3 的**明确 Codex 额度耗尽证据**（耗尽/配额不足）。其他仅有 429 或限流、超时、空 wait、一般 `adapter-failed`、适配器不可用、模型/档位不匹配、空回信、未知错误一律不是额度证据，不切本地。

**额度证据登记**（每条证据一行；原文可另存 `.esd/route/<时间>-quota.txt`）：

| 时间 | 阶段（HELLO 起步/中途） | thread_id / REQUEST-ID / seq / role / meta.code | 原始文本摘录与字段来源（`role:error.text`、`thread.lastError`、工具错误原文等） | 分类（明确额度耗尽/非额度/未知） | D 决定与状态 |
| --- | --- | --- | --- | --- | --- |
| `<ISO>` | `<起步/中途>` | `<...>` | `<逐字摘录，含字段路径>` | `<额度耗尽 / 非额度 / 未知>` | `<QUOTA-EXHAUSTED / 不切换 / ROUTE-STOPPED>` |

**本地补位实例登记**（只写 DSH 工具实际可读的信息；不可见字段写“未知”，不得编造）：

| 角色 | 实例名/描述（`subagent` 返回） | 身份/终态证据（`list_agents`/完成消息/消息编号/时间） | provider / model / reasoning_effort（实际可见；未知写未知） | 创建依据（额度证据） | 创建时间 | 交接/连续异常中断/换型记录 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Supervisor（本地补位） | `<...>` | `<...>` | `<应显式 linkapi / gpt-6.1-terra / high；实测不可见写未知>` | `<证据行>` | `<ISO>` | `<交接待办/已写块/VERSION-ID；连续异常中断次数；是否已换型>` | `<LOCAL-FALLBACK-ACTIVE / LOCAL-SWITCH-GLM / ...>` |
| Scribe（F1，本地只读） | `<每 F 新建>` | `<...>` | `<同上>` | `<证据行>` | `<ISO>` | `<只读；不复用上一 F/上一 S>` | `<只读审查中>` |

**本地路线约定**：不套 `peer_*`、`thread_id`、`native_session_id`、四核、`ESD-REQUEST`/`ESD-REPLY` 或 HELLO；D 用 `subagent` 创建独立实例、首次任务与后续 `send_message` 派活，用 `subagent` 返回与 `list_agents`/完成消息的真实可读状态作身份/终态证据；S 不得由 D 自任或自审，Scribe 每 F 新建且只读，D 与本地 S 不得并发写。本地补位的模型/档位必须显式指定；模型确证不可选、档位确证不支持或创建失败即停报；仅实际生效值不能独立核实时记未知并继续。**中途切换**前须按 protocol §0.3 独立确认旧回合原生终态、无在途写入、实测版本、写权四项，全过后冻结当前版本、交接待办/已写块并记交接哈希；旧线程记 `QUOTA-HANDED-OVER`，不再续用，旧回信永不验收。**不稳定处置**：同一轮中断视作门没过、打回同一本地实例；累计连续异常中断达三次后须确认旧实例已停写且写权唯一，任一不明即停报，才换新实例，交接当前进度/版本/已写内容并将模型改为 `provider: iop-model`、`model: glm-5.3`、`reasoning_effort: high`（`LOCAL-SWITCH-GLM`）；除用户判定上下文过载并在任务后弃用外，更换是暂时的，S 下一讨论轮或 Scribe 同一 F 的下一次复送先试原实例（新 F 须新建）；逐次记录中断次数与证据。

## 3. 请求与回执

| REQUEST-ID | 发出 seq | 角色 | 种类 | 轮次 | 输入 VERSION-ID | 输出 VERSION-ID | 状态 | 回信 seq | 下一步/备注 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `<ESD-...-001>` | `<peer_ask 后自 peer_thread get>` | S | HELLO | none | none | none | ACCEPTED | `<seq>` | 已 READY；完整信封（含 TASK-ID/ROUND/REPLY-TO）；显式 sol/high |
| `<ESD-...-002>` | `<peer_send.message.seq>` | S | REVIEW | R1 | `<sha>` | `<sha>` | ACCEPTED | `<seq>` | 机械门跑法见下 |
| `<ESD-...-003>` | `<...>` | S | GATE-FIX | R1 | `<sha>` |  | WAITING |  | 超时不重发，续读游标见下 |

状态枚举：`PREPARED`（已写请求文件、记录了拟发送文本）→ `SENT` → `WAITING`（可带 `TIMEOUT-OPEN`）→ `ACCEPTED`（信封/版本/磁盘/门全通过）或 `NEED-INPUT` / `BLOCKED` / `CONFLICT` / `DUPLICATE` / `REBUILT-OUT` / `SESSION-UNVERIFIED` / `SESSION-BROKEN`（原生会话连续性未核或断裂，阻塞；见 `references/codex-channel.md` §1.1）。**`PREPARED` 只表示本地请求文件已备好，不证明 `peer_send` 未执行、更不证明远端未收到**：桥在返回前已把用户消息追加进线程（`sendMessage` 先 `appendMessage` 再跑回合），中断/超时/报错都可能发生在追加之后。故 `PREPARED` 与 `SENT` 之间的任何中断都按 `REQUEST-ID`、`thread_id` 到原线程全量检索（`peer_thread get`）：已有该请求消息就按已发送处理并续读；未明则停手报用户；**不得据 `PREPARED` 重发或重投**。`GATE-FIX`（Supervisor）/`SCRIBE-RECHECK`（Scribe）不改变原轮次；是否沿用原输入版本按通道手册 §6.2——`PARTIAL-WORK`/版本冲突时旧签失效，以冻结后的实测版本为新输入。

**监督路由状态**（不同于请求状态；记 §2A 与 §7）：`CODEX-DEFAULT`（默认 Codex 路线）→ `QUOTA-EXHAUSTED`（起步即额度耗尽、直接本地补位）或 `QUOTA-HANDED-OVER`（中途证据成立、旧 Codex 线程已完成安全交接且不再续用）→ `LOCAL-FALLBACK-ACTIVE`（本地补位中；连续三次异常中断换型时记 `LOCAL-SWITCH-GLM`）→ 结束；任一无法分类/安全条件未明即 `ROUTE-STOPPED`（停手续读或报用户）。这些状态只由 `references/protocol.md` §0.3 的明确额度耗尽证据触发；非额度错误永不写成这些状态。本地路线不使用本表 §3 的 ESD 信封/seq 游标。

## 4. 游标（默认 Codex 路线的续读依据）

- 规则：`after` 为下一次 `peer_wait` 的 `after` 参数；发出正式请求后 `after = 发出消息的 seq + 1`；收到回包后 `after = 回包 next_cursor`（原样写，不再加减）；空返回不改。
- HELLO 后：用 `peer_thread get` 所得最后一条消息 seq + 1 初始化。
- **HELLO 定位限制**：`peer_thread list` 最多返回 200 条且按创建时间倒序截断；超时后未命中该请求号不证明线程不存在。不得据此换号重 HELLO 或重建；记录已知请求号/特征/等待状态，停手报用户（见 `references/codex-channel.md` §1、§6.4）。
- 本地补位没有 `thread_id`/`after` 游标：按 §2A 的实例名、`send_message` 消息编号与 `list_agents` 可读状态恢复。

| thread_id | after（下次读取起点） | 最后已处理 seq | 最后更新 | 说明 |
| --- | --- | --- | --- | --- |
| `<thr_...>` | `<n>` | `<n>` | `<ISO>` | `<正常/超时续读>` |

## 5. 每轮验收记录

| 轮次 | 请求 ID | S 回信状态 | 版本核对 | 原生会话连续性（终态 seq / `meta.sessionId` / `thread.remoteSessionId`；仅默认 Codex） | `check_contract` 退出码/要点 | `derive_pending` 结果 | 人工闸门 | D 决定 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| R1 | `<...>` | DONE | `<同版/冲突>` | `<通过：seq=…；两者均=基线；或 不一致→阻塞>` | `<0；V..>` | `<球在...>` | `<通过/待...>` | `<继续/打回>` |

机械门原始输出另存 `.esd/gates/R<n>-check.txt`、`derive-pending.txt`；基线 `.bodyhash` 更新前后哈希记入本节。

**原生会话连续性记录**：每回合终态后核该回合最终 `assistant` 的 `meta.sessionId` 与 `thread.remoteSessionId` 均等于本线程 `native_session_id` 基线，并记其 `seq`；每次 `peer_send` 前再核 `thread.remoteSessionId` 未变。任一缺失/不一致 → `SESSION-UNVERIFIED`/`SESSION-BROKEN`，不得以该回信验收、不得在原线程发下一棒，停手报用户（`references/codex-channel.md` §1.1）。这些连续性要求只约束旧线程续用/业务验收；经用户裁决的 §6.4 重建另做安全四项，不要求连续性成立（见 `references/codex-channel.md` §6.4）。**Codex 明确额度耗尽时按 `references/protocol.md` §0.3 做中途安全交接并改本地补位，不走本条的重建；旧回信永不验收。本地补位回合不适用本列；其身份、只读、唯一写者与连续异常中断计数记 §2A。**

## 6. `(F<n>)` 誊写与 Scribe 轮次

| 誊写轮 | 交付物 VERSION-ID（进） | D 改动范围（行/章节） | Scribe 线程/实例 | 送检请求 | Scribe 轮次 | 回信结论 | 实质问题退回？ | F 块已写？ | `.bodyhash` 已重置？ |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| F1 | `<sha>` | `<...>` | `<thr_... 或本地 subagent 实例名>` | `<SCRIBE-REVIEW id 或本地派活消息编号>` | 1 | `<无意见，誊写通过/P...>` | `<否/是：退回 E>` | `<是/否>` | `<是/否>` |

默认 `codex-desktop` 路线每 F 新建 `codex-desktop` 线程；`references/protocol.md` §0.3 的本地补位路线每 F 新建只读本地 subagent（不复用 S 或上一 F 的 Scribe）；两种路线在同一 F 内复送复用本 F 的 Scribe 实例，且 Scribe 始终只读。

## 7. 异常、恢复与决定记录

| 时间 | 事件 | 证据（seq/文件哈希/门输出） | D 处理 | 是否重发（必须为“否”；任何中断/超时都不重投） |
| --- | --- | --- | --- | --- |
| `<ISO>` | `<peer_wait 超时>` | `<after 未变，无新消息>` | `<记 TIMEOUT-OPEN，继续/报用户>` | 否 |

**发新请求前四核留痕（只适用默认 Codex 路线）**：每次 `peer_send` 前（含 `REVIEW`、S 的 `GATE-FIX`、Scribe 的 `SCRIBE-REVIEW`/`SCRIBE-RECHECK`）在本节记录：① 原生终态证据（上一请求最终 `assistant` 回信 seq/role/meta——即使信封不合规/业务不合格也可作回合终态证据；或带 `meta.code` 的 `role:error`、线程 `failed/closed`；首次正式请求的上一回合为 HELLO，其 READY 或失败终态即终态）；同回合核对 `meta.sessionId` 与 `thread.remoteSessionId` 等于台账 `native_session_id` 基线（`references/codex-channel.md` §1.1；每次 `peer_send` 前再核 `thread.remoteSessionId`），缺失/不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 阻塞；区分“回合终态证据”与“业务验收合格”；`status: open`、空 `peer_wait`、磁盘已变、D 超时不算终态；② 无在途写入（终态后无新消息，终态确认后与发送前受控文件 `SHA-256` 两次只读核对一致，或宿主明确空闲/无活动回合证据；`status: open` 或单次哈希不算独立确认）；③ 实测 `VERSION-ID`：与请求/台账比对；若已变更按通道手册 §6.2 冻结——先核明本地归属、冻结当前实测为新补正输入、记旧签失效并以其重过四核，归属不明即停止；④ 写权结论（唯一授权写者、无并发；Scribe 只读）。任一未明只续读、不发送；四核全过并留痕后，才可按规则以新请求号发出补正（Supervisor 用 `GATE-FIX`；Scribe 用 `SCRIBE-RECHECK`）。**按 `references/protocol.md` §0.3 切到本地补位后不使用本段四核；本地路线记录见下段。**

**逐次新建授权留痕**：任何因失败重试、会话断裂或换 harness 而另建线程，都须在本节记录用户对该次新建的明确授权：用户原话（或消息标识与时间）、授权范围（哪个角色/哪次新建，是否含重建）、当时说明的失败原因与拟建线程；泛泛“继续/再试”不算新线程授权。初始任务只授权正常流程的首次建组；无明确授权不新建（`references/codex-channel.md` §0.4 第 6 条）。

**§6.4 重建安全核验留痕**：经用户明确裁决后、发新 HELLO 前，按通道手册 §6.4 在本节记录“重建安全核验”（安全四项）：① 旧回合原生终态证据（旧 `assistant`/`role:error` 均可作终态证据；`role:error` 无 `sessionId` 不影响）；② 无在途写入；③ 实测版本；④ 写权结论；另记用户裁决摘要、旧→新 `thread_id` 与 `native_session_id` 基线、重建原因。**不是 §6.2 四核全过，不要求原生会话连续性成立**；旧回信只作终态证据，永不验收；四项任一未明不重建。**Codex 明确额度耗尽不走 §6.4 重建，而按 `references/protocol.md` §0.3 做中途安全交接（见 §2A）。**

**Codex 额度耗尽与本地补位留痕**：逐条记 §2A 的额度证据（时间、阶段、thread/REQUEST/seq/role/meta.code、字段来源、原文、分类）；**起步**记 `QUOTA-EXHAUSTED` 与本地 S 实例；**中途**记旧回合终态、无在途写入、版本、写权四项独立确认与结果、冻结版本/交接清单、旧线程 `QUOTA-HANDED-OVER`、新本地实例、旧回信永不验收；记本地连续异常中断次数、三次后换型（`iop-model`/`glm-5.3`/`high`，`LOCAL-SWITCH-GLM`）及“S 下一讨论轮或 Scribe 同一 F 的下一次复送先试原实例（新 F 须新建）”决定；不可分类/安全未明记 `ROUTE-STOPPED` 并停手。本地不套四核/连续性/ESD 信封，全部以 DSH 实际可读证据为准。

## 8. 交付核对

- 签序：早停确认（E 接受原文）→ S 零异议 → 门过 → D 誊写 → Scribe「无意见，誊写通过」→ D 写 `(F<n>)[Assistant] 正文誊写` → `-UpdateHash -ConfirmRegistered` → 最终两门通过 → D 交付。
- 交付时对交付物/讨论文档重新输出的 `VERSION-ID` 与 `check_contract`/`derive_pending` 结果：`<粘贴>`。
- 交付后 `(U<n>)`：Supervisor 默认用原 `thread_id`（本地补位路线用原本地 S 实例）；进入新誊写必须新建 Scribe（默认新 `codex-desktop` 线程；本地补位路线每 F 新建只读本地 subagent）并另开 F 轮。
- 交付时记明本次监督路由（`CODEX-DEFAULT` 或本地补位状态）与关键台账位置，供复核；不把本地实例/线程标识写成永久事实。
