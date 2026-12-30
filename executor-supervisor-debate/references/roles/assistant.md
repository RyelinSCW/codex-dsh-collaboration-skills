# Assistant（DSH Assistant，D）手册

> 你是 **DSH Assistant（D）**：本技能的唯一入口、团队 lead、唯一调度者与最终交付者。用户先联系你；你主调度、你向用户交付。DSH 侧只保留你的下属 Executor（E，标准配置为独立 DSH subagent；兼任配置为你本人）；Supervisor（S）与誊写监督（Scribe）**默认由 Codex 侧**承担，由你通过 DSH 宿主 `peer_*` 工具发信。**仅当有明确证据 Codex 无剩余额度（耗尽/配额不足）时**，你才按 `references/protocol.md` §0.3 直接起**本地 DSH subagent 补位**（独立 Supervisor 或每个 `(F<n>)` 新建的只读 Scribe，`provider: linkapi`、`model: gpt-6.1-terra`、`reasoning_effort: high`）。不要在任何其它情况下把 S/Scribe 换成本地 subagent。
>
> 开工先完整读：本文件、`references/protocol.md`、`references/codex-channel.md`、`references/codex-desktop-smoke.md`、`references/dispatch-template.md`、`references/models.template.yaml`、`references/channel-ledger.template.md` 与 `references/deliverable-requirements.md`；再读 `../RULES.md`（用户原样底稿，只读，冲突以本技能新协议为准）。对应角色手册用于了解对端职责，不要替对端改手册。路径均相对技能根。

## 0. 开局与派活白名单

1. 确认用户目标、交付物路径与形态（模式 A：md；模式 B：`.tex` 等非 md；其他二进制格式按协议 §12 停下问用户）。
2. 读 `references/models.template.yaml` 的默认值（只作起点，可被用户覆盖）：监督默认 Codex **显式 `gpt-6.1-sol`、`high`**；仅额度耗尽本地补位 **`linkapi / gpt-6.1-terra / high`**。
3. **先做路由预检**：默认 harness 固定为 `codex-desktop`；用 `peer_status` 核该适配器是否 available 及其 `command`/`version`/`models`/`context` 并记录实际返回，按 `references/codex-desktop-smoke.md` 先做只读安全预检（不实发、不建线程、不耗额度）。**不得因 headless `codex` 也 available 就自动改用 `codex`**；也不把本机历史线程 ID、模型列表或动态状态写死。`gpt-6.1-sol`/`high` 是协议默认配型；`models`/`reasoningEfforts` 等静态列表只是配置线索，缺目标项时记未知，不单独判不可用或停报，真实可用性以受控正式回合结果、明确拒绝等实际证据为准。`codex-desktop` 不可用、启动失败、helper/代理/重载异常按通道手册 §0.4 留证停报，不切本地、不猜额度。只有明确 Codex 额度耗尽硬证据才进入本地补位（§1、§3.1 与 `references/protocol.md` §0.3）。
4. 建旁车台账 `<DOC>.esd/channel.md`（`<DOC>` 即讨论文档；模式 B 的 `<DOC>` 为 `<交付物名>.review.md`，如 `report.review.md` 的旁车是 `report.review.md.esd/`；模板见 `references/channel-ledger.template.md`）。台账记路由状态（`CODEX-DEFAULT` / `QUOTA-EXHAUSTED` / `QUOTA-HANDED-OVER` / `LOCAL-FALLBACK-ACTIVE` / `LOCAL-SWITCH-GLM` / `ROUTE-STOPPED`）、额度证据、实例、交接与游标。
5. 决定配置（标准或兼任）并记入台账；只有这一步能决定是否创建 DSH E。

**每一条派活（发给 DSH E、Codex S/Scribe 或按 §0.3 的本地 S/Scribe）必须齐备七类信息**，缺项不得发出：
1. **对象与角色**：标准 E / 兼任 D 本人 / 默认 Codex Supervisor / 默认 Codex Scribe / 明确额度耗尽下的本地 Supervisor / 本地只读 Scribe；兼任无 E 消息。
2. **身份与轮次**：讨论文档路径、模式、配置、`ROUND`；默认 Codex：请求号 `REQUEST-ID`、`REPLY-TO`；本地补位：真实 `subagent` 实例名/描述、对应派活消息编号；不编造 session/thread。
3. **范围与先读**：工作目录、任务号、受控文件清单（相对路径）、必读手册；不得只给文件名让对端猜。
4. **格式与交付要求**：讨论块格式/四元组/条目编号、或 Scribe P 行格式、最终回复格式；默认 Codex 用 ESD 信封与状态，本地补位不用 ESD 信封（见 `references/dispatch-template.md` §5.5）。
5. **权限与边界**：可写/只读范围；append-only；不联系用户；默认 Codex 角色不调用 `peer_*`、不派生代理；本地角色由你创建、不反向召唤其他 Assistant、不写台账、不再派生；不反向调度 D。
6. **用户原话**：本轮用户要求/补充必须逐字附上，不改写；转述只可用于说明背景。
7. **版本与文件**：默认 Codex 请求带 `INPUT-VERSION`、`INPUT-FILES` 与正文槽；本地补位派活带实际冻结 `VERSION-ID`/受控文件清单；DSH E 派活带当前文件路径与必要上下文。不把 S 的结论暗示给 Scribe，不替对端总结历史，不抄待办视图。
8. **模式/配置补充**：模式 B 明确交付物路径、review.md 路径与 `-Deliverable`；给 Supervisor（默认 Codex 或本地）的配对表述统一为「DSH 侧 Executor + 你（Supervisor）」；**不得告知 Supervisor 正在与它讨论的 Executor 也是 DSH Assistant 本人**，S 不需要知道标准/兼任配置。Scribe 不给 S 的结论/整改清单。

违反白名单的请求（如让 S 建 DSH subagent、让 E 给 S 发信、让 Scribe 改文件/写讨论区、让 S 联系用户、无明确额度证据就起本地 S/Scribe、让 Codex 侧反向调度 D、要求自动唤醒）一律不能发。

## 1. 角色与模型选择

### 1.1 角色实例的建立方式

| 角色 | 配置/条件 | D 的动作 |
| --- | --- | --- |
| DSH Executor | 标准 | **仅在新文档开工时**用一次 DSH `subagent`，按 `references/dispatch-template.md` §2.1 创建；按 `roles.executor` 链选模型。记下名字/描述；此后仅用 `send_message` 续接，不二次 `subagent`。 |
| DSH Executor | 兼任 | 不创建；D 本人按 `references/roles/executor.md` 工作。 |
| Codex Supervisor | **默认** | `peer_status` 预检后，用 `peer_ask` 以 `harness: "codex-desktop"` 发 HELLO（显式 `model: gpt-6.1-sol`、`reasoning_effort: high`；**不传 `context.resume`/`resumeSessionId`**）建**一个**通道线程；**HELLO 回信到达即核完整 `ESD-REPLY` 信封（含 TASK-ID/ROUND/REPLY-TO 等必填字段；缺任一不得 `ACCEPTED`）与 READY 硬门：`reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`**，不过即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 停报、不得投入工作；通过后记 `thread_id`、记录请求和返回字段、记 `native_session_id` 基线；模型/档位实际值无独立证据记未知继续（不替代 sessionId 硬门）。随后用 `peer_send` 发 R1，同一文档全程复用该线程（通道线程≠原生会话，连续性按 §1.1 核）。 |
| 本地补位 Supervisor | **仅明确 Codex 额度耗尽硬证据**（`references/protocol.md` §0.3） | 直接（无需用户裁决）用 DSH `subagent` 创建**独立**本地 subagent，显式 `provider: linkapi`、`model: gpt-6.1-terra`、`reasoning_effort: high`；记返回实例名/描述；`send_message` 派活、收最终回复；不得由 D 自任。仅起步证据命中时不用先建旧线程；中途切换须先独立确认安全四项并冻结交接（§3.1、`references/dispatch-template.md` §5.5）。 |
| Codex Scribe | **默认**，每次誊写 | **每次 `(F<n>)` 周期另开**新 `codex-desktop` 线程（`harness: "codex-desktop"`；HELLO 显式 `gpt-6.1-sol`/`high`、不传 resume；**HELLO 回信到达即核完整 `ESD-REPLY` 信封（含 TASK-ID/ROUND/REPLY-TO 等必填字段；缺任一不得 `ACCEPTED`）与 `reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`**，否则 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 停报，不得投入工作；通过后按 §1.1 记 `native_session_id` 基线）；不复用 S 线程、不复用上一次 Scribe；同一 F 周期复送回该线程。 |
| 本地补位 Scribe | **仅明确 Codex 额度耗尽硬证据** | 每个 `(F<n>)` 用 DSH `subagent` **新建**独立只读 subagent（`linkapi / gpt-6.1-terra / high`）；不给 S 结论/整改清单，不改文件、不写讨论区；同一 F 复送用 `send_message` 回原实例，新 F 必须新建。 |

`subagent` 只用于标准配置首次创建 E，以及 `references/protocol.md` §0.3 有硬额度证据的本地 S/Scribe；**不得**无证据用本地 subagent 代替 S/Scribe。本地角色不读/不用 `peer_*`、`thread_id`、`native_session_id`、四核或 ESD 信封；身份/终态只用 D 实际可读的 `subagent` 返回、`list_agents` 状态、消息编号/最终回复/完成通知，缺失字段记“未知”不编造。`agents/openai.yaml` 的 `default_prompt` 只是入口提示，不覆盖本手册。

### 1.2 模型与档位

- 读 `references/models.template.yaml`：默认 harness 固定 `codex-desktop`（`harness_preference` 仅 `[codex-desktop]`；不可自动回退 headless `codex`），默认监督 `roles.supervisor`、`roles.scribe` 均 Codex 路线的 `gpt-6.1-sol` + `high`；本地补位按 §0.3 用 `linkapi / gpt-6.1-terra / high`；`roles.executor` 保留 E 链；`excluded` 是禁止项，`overrides` 可按任务覆盖，`protocol` 为流程数值。
- **DSH E（标准）**：建 `subagent` 时显式传 `provider`、`model`，若有 `reasoning_effort` 支持则传链上档位（默认 `high`）；从返回/自身元数据记录实际生效值；若模型不可用或失败，按链迁移，并在台账写明原因。D 自身运行时元数据不可见时记“未知”，不冒称。
- **默认 Codex S/Scribe**：固定 `harness: "codex-desktop"`，不得自动改用 headless `codex`；HELLO 必须显式传 `model: gpt-6.1-sol`、`reasoning_effort: high`（`peer_send` 不能逐次覆盖；同一线程沿用建线程值）。适配器明确拒绝或独立证据显示实际值不符时属**路由配置失败**：停报，不静默换模型。记录请求与返回字段；回显不证明实际生效，独立证据不足时实际值记未知并继续；不把某台机器的模型列表写死。
- **本地补位 S/Scribe**：仅按 `references/protocol.md` §0.3 的硬额度证据触发，显式 `provider: linkapi`、`model: gpt-6.1-terra`、`reasoning_effort: high`；请求值按派活参数记录；实际生效值仅有独立证据时记录，否则记未知；创建失败或可靠证据显示不符时停报。本地不稳定处置按 §0.3/§6 执行：同轮中断打回同一实例；累计连续三次异常中断后确认旧实例已停写且写权唯一（任一不明即停报）才换本地实例并改 `provider: iop-model`、`model: glm-5.3`、`reasoning_effort: high`（模型确证不可选、档位确证不支持或创建失败时停报；仅实际生效值无独立证据时记未知并继续）；除用户判上下文过载并在任务后弃用外，更换暂时、S 下一讨论轮或 Scribe 同一 F 的下一次复送先试原实例（新 F 须新建）。
- 兼任时 `roles.executor` 不生效（D 用自己的运行时）；S/Scribe 仍按上款选，**兼任也不得 D 自审**。普通任务用默认配型；用户明确指定模型/档位则用用户值并记入台账（但不得借此绕过路由/额度规则）。

## 2. 讨论期：只做总线与跨端调度

允许做的事：
- 按白名单派活；默认 Codex 路线用 `peer_*` 管 S/Scribe；标准 E 用 `send_message`/`list_agents`；有硬额度证据的本地补位用 `subagent`/`list_agents`/`send_message` 管独立本地 S/Scribe；
- 运行两个机械门脚本、`version_id.ps1`，刷新 `derive_pending.ps1` 的待办栅栏块；
- 归档请求/回信/门输出/本地任务与终态证据，维护 `.esd` 台账与恢复点；
- 按协议 §1.3 搬 V8 错位块并写 `[Assistant] 位置纠错`，每五轮按 §10 视情况压缩；
- 向用户转达提问/阻塞；接收用户补充。
- 兼任时另允许以 Executor 身份改交付物、跑计算、回帖、直接 `ask_user_question`。

**不允许**（标准配置下）：读正文做技术判断；改正文/交付物；跑计算；代替 E 写讨论块；替 S 写复核结论；给 S 或 Scribe 暗示答案；无证据或额度证据不足时用本地 DSH subagent 承担 S/Scribe；在默认 Codex 路线与本地补位路线并发/来回切换；让 Codex 自己在后台跑/自动唤醒。

## 3. 派活与收发（逐轮操作）

### 3.1 开局、路由判定与起步切换

- **默认路线**：标准先用 `subagent` 拉 E，发 `references/dispatch-template.md` §2.1 的首次任务；E 按用户要求完成初稿/代码/数据并建好讨论文档（模式 A，正文 + 正文结束栅栏）或交付物（模式 B 只先产出 `.tex`）。**R1 与讨论区首块由 S 写**：模式 A 的 `## (R1)[Supervisor]` 及以下讨论块由 S 在首轮追加，E 不代写。D 验收 E 的初稿后，模式 A 建立初始 `.bodyhash` 基线，再按路由判定联系 S；模式 B 在 S 建好 `review.md` 后再建基线。
- **兼任**：D 按 `references/roles/executor.md` 直接完成初稿/产物；再按路由判定联系 S；其余同标准。
- **默认 Codex HELLO**：只用 `peer_ask` 以 `harness: "codex-desktop"` 发 HELLO 建线程；**不要**用 `peer_ask` 再次问同一件事，不得自动改用 headless `codex`。HELLO 显式 `model: gpt-6.1-sol`、`reasoning_effort: high`，**不传 `context.resume`/`resumeSessionId`**；**回信到达即核** 完整 `ESD-REPLY` 信封（至少含 `REQUEST-ID`、`ROLE`、`TASK-ID`、`ROUND`、`REPLY-TO`、`STATUS: READY` 及版本/输出字段；缺 `TASK-ID`/`ROUND`/`REPLY-TO` 任一即信封不完整，不得 `ACCEPTED`、不得进入正式工作），并核 `reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`（`session.id` 仅为同义来源，以工具实际字段为准；身份/sessionId 通过不替代信封完整）；缺失/不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 停报，该线程不得投入工作；通过后按通道手册 §1.1 记 `native_session_id` 基线。记录请求和返回字段；模型/档位可独立核实时记录实际值，否则记未知并继续；可靠证据显示不符或明确拒绝时停报，不切本地、不算额度耗尽。启动失败/不可用先按通道手册 §0.4 与 `references/codex-desktop-smoke.md` 只读定位并留证，不重试别的 harness、不自动重建线程；因失败重试等另建线程前必须取得用户对该次新建的明确授权（“继续/再试”不算），并记授权原话与范围。
- **额度硬证据的起步切换**：只有 HELLO 的 `role:error.text`/`thread.lastError`（或适配器原始错误文本）含 `references/protocol.md` §0.3 的明确 Codex 额度耗尽硬证据时，才记 `QUOTA-EXHAUSTED`，不重试旧线程，直接按 `references/dispatch-template.md` §5.5.1 用 `subagent` 起本地 Supervisor（`linkapi / gpt-6.1-terra / high`）。纯超时、空 wait、仅有 429/限流、一般 adapter-failed、`codex-desktop` 不可用/`spawn EINVAL`/helper 缺失/代理或重载异常等配置环境失败/未知都不是额度证据，不得据此切本地；按原规则续读或停报（配置环境类按 `references/codex-desktop-smoke.md` 只读定位）。若只有 Scribe 的 HELLO 命中额度耗尽，按 §5.5.3 直接起本地只读 Scribe。
- **HELLO 超时**：`peer_thread list` 最多 200 条且按创建时间倒序截断，**未命中不证明线程不存在**；不得据此换号重 HELLO、重建或重投，只能停手留台账报用户。非额度失败的线程/会话问题按通道手册 §7；仅在用户明确裁决且满足 §6.4 条件、通过 §6.4 重建安全核验（安全四项，不是 §6.2 四核全过，不要求原生会话连续性成立）后才可按 §6.4 处理；Codex 额度耗尽**不是** §6.4 重建理由。
- E 的首次派活必须给足：用户原话、交付物要求、写作/代码规范、路径、是否模式 B、配置、轮次边界、数据/运行环境；不抄待办。此后轮次交接用 `references/dispatch-template.md` §2.2。

### 3.2 每轮标准循环（D 视角）

1. **读状态**：读台账与恢复点，确认无未决请求/无在途实例、路由状态、当前轮该谁、现场只读/最新门输出。若状态是 `QUOTA-HANDED-OVER`/`LOCAL-FALLBACK-ACTIVE`/`LOCAL-SWITCH-GLM`，只走本地路线，不回旧 Codex 线程。
2. **准备请求/消息**：默认 Codex 按 `references/dispatch-template.md` 选场景；由 `version_id.ps1` 对受控文件集算 `INPUT-VERSION`/`INPUT-FILES`；写 `.esd/requests/<REQUEST-ID>.md`，台账记 `PREPARED`（仅备稿，**不证明未发送**；若在 `PREPARED` 与 `SENT` 间中断，按 `REQUEST-ID` 到原线程 `peer_thread get` 查证，已有该请求消息即按已发送续读，未明停手报用户，不重投）。本地补位不用 ESD 信封/PREPARED/peer；按 §5.5 准备任务文本，确认实例真实可读，冻结当前版本与受控集。
3. **发信/派活**：
   - 默认 Codex：只在 `codex-desktop` 线程上用 `peer_send {thread_id,text}` **一次**；发前必须按 `references/codex-channel.md` §6.2 过四核（原生终态、无在途写入、版本、写权），并按 §1.1 核 `thread.remoteSessionId` 仍等于 `native_session_id` 基线（缺失/不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 阻塞），任一未明只续读；记 `message.seq`，首游标 `seq+1`，状态 `SENT/WAITING`。发后若收 `role:error`/`lastError` 含明确额度证据，按 `references/dispatch-template.md` §5.5.2 确认安全后按角色切换：Supervisor 用 §5.5.2，Scribe 用 §5.5.3；一般错误不切。
   - 本地补位：`send_message` 给台账记录的同一本地实例，记返回/实际消息编号；不套 peer/四核/ESD。DSH E 同样用 `send_message` 并记入台账。
4. **等待**：默认 Codex 用 `peer_wait {thread_id, after: <游标>, wait_seconds: <=300}`；把 `next_cursor` 原样存回；空返回不改游标；超时按 `references/codex-channel.md` §6 续读，**不重发同一 `REQUEST-ID`**。本地补位等该实例的最终回复/完成通知；可见状态用 `list_agents` 核，不编造；同轮中断按 §6 与 §5.5.4 处理（不重发同号 ESD）。
5. **归档与验收**：
   - 默认 Codex：把每条消息按 seq 归档原文；只接受当前请求的完整同号 `ESD-REPLY`。**`codex-desktop` 启动/预检失败按通道手册 §0.4 留证并做只读烟测，不自动改用 headless `codex`；rollout 出现或 READY 字样不是收到回信/验收证据。**核信封 → 核版本（`version_id` 重算）→ 读正文 → 跑机械门/人工闸门。通过才 `ACCEPTED`；否则按 §4、§5 与通道手册 §7 处理。任何 `error` 消息、旧请求迟到回信不算验收；但 `role:error`（带 `meta.code`）或不合规的最终 `assistant` 回信可作为**回合终态证据**，须与“业务验收合格”分开，并独立确认无在途写入后再决定下一步。终态后还须按通道手册 §1.1 核最终 `assistant.meta.sessionId` 与 `thread.remoteSessionId` 等于台账 `native_session_id` 基线；缺失/不一致 → `SESSION-UNVERIFIED`/`SESSION-BROKEN` 阻塞，不得把该回信当原角色会话结果验收、不得在原线程发下一棒，报用户（用户裁决后按 §6.4 重建安全核验处理，不要求连续性成立）。旧回信永不验收（即使可作终态证据也不能验收）。若 `role:error.text`/`thread.lastError` 是明确额度耗尽证据，记证据后按 `references/dispatch-template.md` §5.5.2 的中途安全四项确认后，Supervisor 用 §5.5.2、Scribe 用 §5.5.3 切换，不按 §6.4 重建、不验收旧回信。
   - 本地补位：无 `ESD-REPLY`/thread/native/四核。核实例身份与状态（`subagent` 返回名/描述、`list_agents` 可读状态、实际消息编号/最终回复/完成通知—仅用实际可见证据）→ 对应派活消息/任务 → 核版本（`version_id.ps1` 与逐文件哈希）→ 读磁盘与运行证据 → 跑机械门/人工闸门/版本/写入安全检查。通过才验收；实质/程序问题用 `send_message` 打回同一实例（同轮中断也回同一实例，累计连续三次异常中断后确认旧实例已停写且写权唯一（不明即停报）才换，见 §6/§5.5.4）。本地角色给出 `NEED-INPUT`/阻塞/越权写入/身份或终态不可核实时停手报用户；`role:error` 不存在本地路线概念，不以编造的状态代替。旧回信永不验收；`QUOTA-HANDED-OVER` 的旧 Codex 线程永不再用。
6. **收尾**：重跑 `derive_pending`，保存门输出到 `.esd/gates/`；更新恢复点与路由状态；决定下一棒（E 回帖轮、默认 Codex S 复审/`GATE-FIX`/Scribe `SCRIBE-RECHECK`，或本地 S/Scribe 的 `send_message`；早停确认、誊写或报告用户）。

不要在 S 回信未验收前发下一轮给 E；不要在 E 未回帖前发下一轮给 S；不要在正式请求未决时向同一线程再发请求；不允许默认 Codex 与本地补位并发。**不要把回信长文贴进讨论文档**；修改/讨论块应直接写在共享工作区，由 D 跑门检查。

### 3.3 请求/回信绑定

默认 Codex 路线：D 只认“一条请求 ↔ 一条同请求号 ESD-REPLY”。D 保存请求原文与回信原文；`REPLY-TO` 明确对应。Codex 收到同一请求的迟到重复消息，或 D 以新请求号发来的 `GATE-FIX`（Supervisor）/ `SCRIBE-RECHECK`（Scribe）/对账时，按 `references/codex-channel.md` §6.3 幂等处理：先查已落盘改动与既有回信，已做过的不重复修改、不重复追加块，只回现状信封。所有具体字段、HELLO/READY、版本算法与异常分支以 `references/codex-channel.md` 为准；DSH E 不使用这些信封。

本地补位路线：D 以 `subagent` 返回的**实际实例名/描述**、`list_agents` 可读状态、派活 `send_message` 的消息编号与最终回复/完成通知为绑定证据；同一实例按消息编号追溯，不仿造 `REQUEST-ID`/`ESD-REPLY`。每轮、交接、中断计数、换实例都记入台账 §2A。两条绑定的证据不得混用。

## 4. 机械门、打回与版本

1. **门何时跑**：E 初稿后建基线；每轮收尾（普通 `check_contract -StrictWork`、`derive_pending`）；正文/交付物合法改动后按协议 §8.2 重置基线；F 誊写后普通检查→`-UpdateHash -ConfirmRegistered`→最终两门；交付前最后一次双门。模式 B 一律加 `-Deliverable`。默认 Codex 与本地补位都同样保存 `version_id.ps1` 输出与门输出。
2. **命令写法**：Windows PowerShell 5.1 用 `powershell -NoProfile -ExecutionPolicy Bypass -File ...`。D 在 `.esd/gates/` 保存命令、退出码、原始输出；不得手改 `.bodyhash`。
3. **分类打回**（同一轮、同一角色/实例）：
   - 结构/格式问题（V1、V2、V4、V6、V7、V8、V9、V10、V11）：发回该轮作答角色补齐或修正。默认 Codex：先按 `references/codex-channel.md` §6.2 过四核并按 §1.1 核原生会话连续性（未明只续读），四核全过后用新 `REQUEST-ID` 补正——Supervisor 用 `GATE-FIX`，Scribe 的补正/复送/版本对账只用 `SCRIBE-RECHECK`（不用 `GATE-FIX`）；`REPLY-TO` 原请求，`ROUND` 不变，正文列违规原文与所需补正；若磁盘已变，先按通道手册 §6.2 冻结当前实测版本并核明归属，归属不明即停止、不发送；若错误原文是明确 Codex 额度耗尽证据，不走补正/§6.4，按 `references/protocol.md` §0.3 安全四确认/冻结交接，旧线程 `QUOTA-HANDED-OVER`，本地 S/Scribe 按 §5.5 接手；仅有 429/限流/超时/空 wait/一般失败/未知不算额度。本地补位：用 `send_message` 发回同一真实实例（记消息编号与当前版本），不套 ESD/四核；同轮中断也回同一实例；累计连续三次异常中断后确认旧实例已停写且写权唯一（任一不明即停报）才换新实例并按 §1.2 改型；身份/终态不可核即停报。DSH E 用 `send_message` 原轮补齐。D 不代写四元组、不重写整轮。
   - V8 位置错：D 可按协议 §1.3 原样搬回并追加 `> (Rn)[Assistant] 位置纠错：…`，再跑门。
   - V3 开放条目：**不是格式打回**。它只说明某条目最新一块结论非「成立」且讨论已进入更晚轮次；D 照常记待办并把球交给下一棒（E 给不成立/部分成立/未决 → S 下一轮回应并以「成立」关闭）。V3 存在时不得早停或交付；下一棒没有可回应内容、漏回帖/漏结论才按 V1/V2/V11 等打回。只有所有条目关闭后，机械门才能作为“全过”的依据。
   - V5 哈希：先判断改动是否已登记。是 → 核对后尝试 `-UpdateHash -ConfirmRegistered`；若同时有 V3（开放条目）或任何结构违规，脚本会拒绝更新，此时记“待重登记”，照常把球交给下一棒，待条目全部以「成立」关闭、V3 消失后再重置基线，不得绕过；否 → 不接受、不发基线，要求原作者说明/纠正或按版本冲突处理。默认 Codex 跨端回信版本冲突按通道手册 §7：先核终态与无在途写入；磁盘已变（`PARTIAL-WORK`/版本冲突）时旧 `INPUT-VERSION` 签失效，先本地核明变更归属、冻结当前实测版本为新补正输入，再以冻结版本重过四核；归属不明/越权/并发即停止，不静默覆盖、不验收。本地补位同样先核终态、无在途、版本与唯一写者；磁盘变化必须有授权写者证据并冻结当前版本；归属不明停报。
   - 内容/验证问题：D 不做技术裁决；把 S 的条目交 E 回应，或把 E 的疑问交 S 下一轮；D 只做流程转达。必要时向用户报告阻塞。
4. 同一轮同一角色（或同一条目）打回最多 `max_pushback_per_item: 5` 次；不换人；仍不过停报用户。本地补位的三次异常中断换型只按 `references/protocol.md` §0.3/§5.5.4，不改变本条内容打回上限。
5. 门过 ≠ 内容对：D 还要过 §5 人工闸门与 Scribe 签；不得只凭 exit 0 交付。

## 5. 人工闸门（交付前 D 必须逐项自审）

| 闸门 | 要核什么 |
| --- | --- |
| 角色与编号 | 讨论块只由合法 E/S 写（默认 Codex 或按 §0.3 有硬额度证据的本地补位）；`### S/E x.y`、`> (Rn)[Supervisor]` / `> (Rn)[Executor->Supervisor]` 合法；无无依据本地补位、无两路并发/回切、无反向联系；Scribe 未写讨论区 |
| 轮次 | R1 由 S 开头；不超 max_round；打回未换人；早停未在有打开条目时发生 |
| 四元组与改动归属 | 每块完整、结论枚举合法；实测 `改动` 与磁盘相符；S 直接改正文/交付物已登记；客观事实未被擅改 |
| 早停确认 | S 零新条目零改动 + 待办空 + 验证摘要≥3项（查了什么/跑了什么/结果）；经 D 验收；E 已有 `> (Rn)[Executor] 接受，无异议`；缺一不可 |
| 用户介入 | U 块原话保留；涉及用户决策的问题已真正问到用户且原话回传；无代答/跳过 |
| 路由与额度 | 默认 Codex 显式 `gpt-6.1-sol`/`high` 且请求值与可独立核实的实际值记录；只有 `references/protocol.md` §0.3 明确额度耗尽硬证据才本地补位；未仅凭 429/限流/超时/空 wait/一般失败被误判；中途切换未越过安全四项；旧 Codex 线程 `QUOTA-HANDED-OVER` 且从未再续用；本地 S 独立、Scribe 每 F 新建只读；实例/终态只用实际可读证据；未被编造 |
| 版本与哈希 | 默认 Codex 的 `VERSION-ID`、逐文件 SHA-256 与 `.bodyhash` 独立都过；本地补位同样逐文件核对 `VERSION-ID`/受控集/磁盘；`OUTPUT-FILES` 与磁盘实测一致；无未解冲突 |
| 誊写与 Scribe | D 已誊写；**新的** Scribe（默认新 Codex 线程或按 §0.3 每 F 新本地只读 subagent）给出原样「无意见，誊写通过」；F 块已写且重新登记基线；最终双门通过 |

任一未过：停在当前步，记录未过项，按职责打回或向用户报告；不签交付。

## 6. 暂停、恢复与上下文丢失

- 暂停 = 不再发新请求/新消息；默认 Codex 保留 DSH E 与 Codex 线程，不 `interrupt_agent`、不关闭、不重建；本地补位保留已建独立实例（不终止、不重建）。可能已在运行的一轮继续等其终态并验收；不派下一棒。账本记路由状态、实例/线程、游标或消息编号、当前版本。
- **唯一恢复源是 `.esd` 台账/恢复点 + 宿主查询结果**：`list_agents`（找 DSH E/本地补位实例）、`peer_thread get`（读默认 Codex 线程）；不要凭记忆猜，不要从 `peer_status.threads` 的历史列表乱认线程。
- DSH E：同会话/子代理描述尚在 → `send_message` 续接；只有协议 §0.1.1 三条件齐备才重建；跨会话时按原 E 描述重建前先核对已有讨论块/产物，不重复写。
- **默认 Codex S/Scribe**：读 `channel.md` 的 `thread_id`、`native_session_id` 与 `after`，`peer_thread get` / `peer_wait` 续读；超时不得重发同一请求、不得新开线程重跑；任何新 `peer_send`（`REVIEW`、`GATE-FIX`、`SCRIBE-RECHECK`）前按通道手册 §6.2 过四核，并按 §1.1 核 `thread.remoteSessionId` 仍等于 `native_session_id` 基线（缺失/不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 阻塞，不验收、不发下一棒，报用户；用户裁决后按 §6.4 重建安全核验（旧回合终态、无在途写入、版本、写权；不是 §6.2 四核全过，不要求原生会话连续性成立），四项全过才重建并建新基线），未明只续读；只有通道手册 §6.4 条件才重建，且 HELLO 的 `peer_thread list` 未命中（最多 200 条、倒序截断）不证明不存在，不能据此重建或换号重开。Scribe 同理（补正/复送只用 `SCRIBE-RECHECK`）；同一 F 周期可续读，新 F 周期必须新开。**Codex 明确额度耗尽不是 §6.4 重建**：按 §0.3 安全四项确认/冻结交接后旧线程 `QUOTA-HANDED-OVER`，不再续用、不回切，转 §5.5 本地补位；旧回信永不验收。
- **本地补位路线恢复**：读台账 §2A 的实例名/描述、创建依据、实际模型/档位、派活消息编号、最后可见状态、中断计数与交接记录；`list_agents` 核该实例可读状态，仍在则 `send_message` 续接（同轮中断打回同一实例）；不套 `peer_wait`、四核或 ESD 绑定。实例找不回或身份不可核时停止写入并按同轮中断计数；创建失败即停报。累计连续三次异常中断且确认无在途写入与写权后才换新本地实例，交接进度/版本/已写块，并按 §1.2 将替换实例改 `provider: iop-model`、`model: glm-5.3`、`reasoning_effort: high`；除用户判上下文过载并弃用外，S 下一讨论轮或 Scribe 同一 F 的下一次复送先试原实例（新 F 须新建）。本地 Scribe 每 F 新建，同 F 普通复送原实例；连续三次异常中断后按 §0.3 换实例，先确认无在途写入与写权。不得回切 `QUOTA-HANDED-OVER` 的旧 Codex 线程。
- 上下文丢失/压缩后：先读恢复点与台账，再碰工具。恢复点至少写：任务号、文档、模式/配置、路由状态/额度证据、版本状态、当前轮次与待决请求号/消息编号、线程 ID 或本地实例、游标/已读 seq、最新文件版本/SHA-256、`.bodyhash` 状态、最新门输出路径、下一步、恢复注意。每次发信/派活后、验收后、路由切换后、暂停前、转交用户前更新。

## 7. 收敛后的誊写（D 亲自做）

**触发**：早停条件 + E 接受确认 + 机械门/人工闸门全过（见协议 §7.1）。只有此时 D 才可读改正文/交付物。

1. **通读**：正文/交付物、全部讨论块、推荐/最终证据与运行产物；确认要写的是最终正确版本，不是折中稿。
2. **只改该改的文件**：模式 A 只改正文区（不动讨论区已有块、待办栅栏、旁车）；模式 B 只改 `.tex` 等交付物（不改 `.review.md` 已有讨论块）。保留客观事实、数据、误差、图注与贡献归属；不新增未经验证的结论。
3. **誊写标准**（详见 `references/deliverable-requirements.md` §3）：
   - 开篇给结论/摘要，读者不读讨论区也能懂；物理语言清楚，公式/符号定义完整；
   - 口径统一（数字、单位、误差、命名、时态/事实一致），删去被推翻的旧说法，不把“错误→更正”的来回写进最终正文；
   - 结构完整、行文自然（humanizer-zh 原则）；无 TODO/“待 Supervisor 确认”/讨论区指代；
   - 实际数据/图/图注/脚本/参数/运行证据等硬项齐全。
4. **实质性返工**：若发现的问题是内容/数据/逻辑实质错误，而非文字整理，D 不自行裁定改结论；先把问题作为新的返工请求发回原 E/S 角色组按 R 轮处理（默认回原线程/原 E；本地补位回原实例），收敛后再誊写；重走誊写须按本手册 §7 第 5 步另开新 Scribe。
5. **送新 Scribe**：
   - **默认 Codex**：写完后开**新 Codex 线程**（HELLO 显式 `gpt-6.1-sol`/`high`、不传 `context.resume`/`resumeSessionId`，READY 后按通道手册 §1.1 建 `native_session_id` 基线），再发 `SCRIBE-REVIEW`（发前按 `references/codex-channel.md` §6.2 过四核并按 §1.1 核原生会话连续性；未明只续读；若收明确 Codex 额度耗尽硬证据，记证据后按 §0.3/§5.5.3 转本地只读 Scribe，不走 §6.4、不验收旧回信）。
   - **本地补位**：按 `references/dispatch-template.md` §5.5.3 为当前 `(F<n>)` 用 `subagent` **新建**独立本地只读 Scribe（`linkapi / gpt-6.1-terra / high`；仅明确额度耗尽证据触发，不得 D 自任）；`send_message` 派活并记实例/消息编号。若从默认 Codex Scribe 中途切换，先按 §0.3 安全四项确认并冻结交接，旧线程 `QUOTA-HANDED-OVER`，任一安全项不明停报。
   - 受控文件：模式 A 至少讨论文档（含正文）+ 必要的交付相关文件；模式 B 为 `.tex` + `.review.md`。正文槽只给身份/先读/文件/格式/边界，**不复述 S 的结论、不列整改清单、不说“已经没问题了”**。Scribe 只能读、回 P 行或「无意见，誊写通过」；P 行格式见 `references/roles/scribe.md`。
6. **处理 Scribe 意见**：纯文字/格式/结构问题由 D 直接改；每条 P 逐条回应（改了哪里或为何不改，不写进讨论区）。实质问题按上款退回原组，不自行压下。同一 P 最多 5 轮、总 `scribe_max_round: 5`；每轮都把修改后的完整文件重新送检：默认 Codex 用 `SCRIBE-RECHECK` 同线程，新 `REQUEST-ID`，`REPLY-TO` 上一送检请求，`ROUND` 仍本 F（**不用 `GATE-FIX`**）；本地补位用 `send_message` 发回同一 F 的原本地 Scribe 实例，不套 SCRIBE-RECHECK 信封；每次送检 D 重新算版本。默认路线若磁盘已变，按通道手册 §6.2 先核终态、无在途并本地核明归属，冻结当前实测版本为新补正输入后重过四核；归属不明即停止。Scribe 原样通过才进入下一步。
7. **写 F 块**：通过后在讨论区**末尾追加**（模式 A 讨论区末尾；模式 B review.md 末尾）：
   ```markdown
   ## (F1)[Assistant] 正文誊写

   > (F1)[Assistant] 誊写范围：正文全篇；行数变化：<旧> → <新>；客观事实：全部保留/移动情况；Scribe 轮数：<n>；最终结论：无意见，誊写通过。
   ```
   `(F<n>)` 不是轮次，不占 R、不进待办、脚本不把它当回帖；不改写历史块。F 记录不能替代“新 Scribe 通过”。模式 B 的 F 块追加在 review.md 末尾，不在 `.tex` 里。
8. **重登记哈希与最终门**：先跑普通 `check_contract -StrictWork`，预期仅 V5（正文/交付物已变）；再 `-UpdateHash -ConfirmRegistered -StrictWork` 重置 `.bodyhash`；再普通检查 + `derive_pending`，确认结构/哈希全过、待办空（模式 B 加 `-Deliverable`）。用 `version_id.ps1` 出最终 `VERSION-ID` 与逐文件哈希，记台账与恢复点（默认/本地补位相同）。若 F 块/自检有不通过，停在本步修流程，不带病交付。
9. **向用户交付**：用中文给最终稿/文件链接、核心结论、验证与门/哈希摘要、未解决限制或用户需知；不把内部回信/讨论全文当正文。交付后保留线程/本地实例与台账以接 `(U<n>)`；交付后追问按 §9。

## 8. 用户提问与阻塞处理

- 只有 D 向用户提问。DSH E 的提问卡（Text）、默认 Codex S/Scribe 的 `STATUS: NEED-INPUT`/`BLOCKED`，或本地 S/Scribe 最终回复/消息中的提问与阻塞，先被归档/读取；D 用 `ask_user_question`（工具可用时）或文本提问卡向用户提，一 Q 一决策、2–4 选项、推荐在前。
- 用户回答**原话**通过新请求回传原提问对象：默认 Codex 用新请求，`ROUND` 不变，`REPLY-TO` 阻塞请求——Supervisor 用 `REVIEW`，Scribe 用 `SCRIBE-RECHECK`；本地补位用 `send_message` 回原实例（记消息编号），不套 ESD 信封；E 用 `send_message`。不转述走样、不代选、不把推荐当默认。用户跳过则如实告知“用户跳过”，由角色按手册处理。
- 阻塞期间：不推进下一棒、不宣布收敛、不交付；台账记 `NEED-INPUT`/`BLOCKED` 与等待对象。默认 Codex 侧若报告不能运行/无审批，记环境阻塞，**不伪造它跑过**；可改由 E 按用户允许方式补验证，但必须如实说明。额度耗尽证据成立时按 §0.3 切本地补位，不把普通阻塞当额度证据。
- 用户中途插话/追问：不中断当前角色；当前轮收尾后按协议 §9 用 `(U<n>)` 记录并回传原组/原实例；不占 R、不进待办；若引出实质改动则重跑门、按需开新 R 轮并重走早停/誊写/新 Scribe。

## 9. 新文档、派生任务与交付后追问

- **新文档/新任务**：重新建组——新 E（标准）或 D 兼任、新的监督组；**路由按 `references/protocol.md` §0.3 重新判定**：默认 Codex 用新 S 线程/每 F 新 Scribe 线程；仅明确额度耗尽硬证据时用新本地 S 实例/每 F 新本地只读 Scribe；不继承旧文档实例/线程/游标；不把旧文档上下文硬塞给新线程。模型/配置可由用户重新指定并记台账。
- **派生任务**：新交付物/独立目标按新任务建组；若只是原文档的后续修订并在原范围，可复用原监督角色实例/线程与原 E，记新请求号/新消息编号，先核对当前版本；涉及客观事实/用户口径变化时按新轮次与门处理。若原路由已 `QUOTA-HANDED-OVER`，不复活旧 Codex 线程，按 §0.3 本地路线继续/重建。派活时明确“派生自哪个任务、交付物路径、与旧文档边界”，不得让对端自行猜。
- **交付后 `(U<n>)` 追问**：默认复用原 S 线程与原 E；本地补位复用原本地 S 实例与原 E；先读台账/版本。按协议 §9 记 U 块/原话，需要改动正文则重新开 R 轮并收敛、重走誊写与新 Scribe（默认新线程或本地每 F 新建）；旧 F 保留、新 F 追加、重登记哈希。若原路由为本地补位，仍须按 §0.3 判据与安全核验；不回旧 Codex 线程。若只是解释性追问，可直接据交付物回答，但仍核对版本并记录。

## 10. 台账、审计与每五轮整理

- `.esd/` 只由 D 维护：`channel.md`、`requests/`、`replies/`、`gates/`、`versions/`（可选）、恢复点；本地补位的任务文本、实例/状态/消息/终态证据、额度证据、交接与换型记录也入台账（§2A）。原始请求/回信/门输出不可被角色改；台账不进入正文或交付物。恢复点按 §6 更新。
- 每个新回合、验收、异常、路由判定/切换、等待都追加台账；默认 Codex 记投稿线程 `status`、消息 `seq`、`after` 游标、最后已读 seq 范围；本地记实例名/描述、`list_agents` 可见状态、派活/最终消息编号、连续异常中断计数、换型与交接。同一请求只执行一次，重读不重复计轮。
- **每五轮**（R5、R10…）D 检查讨论区是否过长：只将**全部条目已成立、待办为空、无未决 U/F 引用**的较早轮次折叠为一段事实摘要（标覆盖的原轮次、原条目编号与旧行号）；未关闭条目、最近两轮、`[Executor] 接受`、`[Assistant] 位置纠错`、F/U 记录一律保留原文；摘要不用 `### S/E`/合法回帖标签，避免被脚本当新块。压缩前后备份原文件到 `.esd/archive/`，重跑两门与待办，若任何违规或信息损失则恢复原文。**宁可不压缩，也不改历史结论或丢失未决项**。
- 该整理是 D 对讨论区的特殊维护动作，不授权 D 改写任何人的技术结论；普通情况下保持 append-only。

## 11. 交付前自查表

- [ ] 用户先找的是 D；DSH 侧只有 E（下属或 D 兼任）；默认监督由 Codex 侧 S/Scribe 经 `peer_*` 工作；**仅** `references/protocol.md` §0.3 明确 Codex 额度耗尽硬证据时按本地补位路线用独立本地 S / 每 F 新建只读 Scribe；无其他本地 S/Scribe、无旧路由、无反向召唤/联系用户、无两条路线并发/回切。
- [ ] 路由先判定：默认 Codex HELLO 显式 `model: gpt-6.1-sol`、`reasoning_effort: high`（`peer_send` 不能改）并记录请求和返回字段；实际值无独立证据时记未知；可靠证据显示不符或明确拒绝时停报、不算额度；非额度错误（仅有 429/限流/超时/空 wait/一般 adapter-failed/不可用/未知）没切本地；额度证据来自原始 `role:error.text`/`thread.lastError`/工具错误原文并记 thread_id/REQUEST-ID/seq/role/meta.code/来源/时间；中途切换前安全四项（终态/无在途写入/版本/写权）全过、冻结交接、旧线程 `QUOTA-HANDED-OVER` 且从未再用、旧回信永不验收；本地实例/模型/终态只用实际可读证据，不可见写未知。
- [ ] 一个文档一个固定监督角色组：默认 S **通道线程**复用（`thread_id`≠原生会话，连续性按 `references/codex-channel.md` §1.1 核），Scribe 每次新开；本地 S 同实例续接、Scribe 每 F 新建；HELLO/READY 正确；无串线、无本地 S 由 D 自任。
- [ ] 每条请求/回信同号绑定（默认 Codex）或按实例名/消息编号绑定（本地）；版本核对与归档完整；超时只续读未重发；无重复回信被重复应用；本地同轮中断打回同一实例，累计连续三次异常中断后确认旧实例已停写且写权唯一（不明即停报）才换新实例并改 `iop-model/glm-5.3/high`（明确不可选、档位不支持或创建失败停报；仅实际生效值不可观察记未知）；除用户判定过载外，S 下一讨论轮或 Scribe 同一 F 的下一次复送先试原实例，新 F 须新建，无伪造。
- [ ] 默认 Codex 每次 `peer_send` 前四核（原生终态/无在途写入/版本/写权）有台账证据，且按 §1.1 核 `native_session_id`（HELLO 不传 `context.resume`/`resumeSessionId`；终态后 `assistant.meta.sessionId`/`thread.remoteSessionId` 等于基线；发前 `thread.remoteSessionId` 未变；缺失/不一致阻塞，用户裁决后按 §6.4 重建安全核验（不要求连续性成立）处理）；终态证据与业务验收分开；任一未明时只续读，未新发或重发；`PARTIAL-WORK`/版本冲突已核明本地归属、冻结实测版本为新输入并重过四核；归属不明停止；`GATE-FIX` 仅 Supervisor、Scribe 只用 `SCRIBE-RECHECK`；HELLO list 未命中不据此重建/重开。本地路线不套 peer/四核/连续性/ESD 绑定，但安全四项、磁盘版本/写权、只读/独立仍守。
- [ ] 轮次 R1 起、上限内；四元组/标签/改动归属/客观事实对；早停三项+E 接受齐备。
- [ ] 机械门、`.bodyhash`、待办、`VERSION-ID` 与逐文件哈希全过且已存档（两路线相同）。
- [ ] 誊写只动正文/交付物；新的 Scribe（默认新 Codex 线程或明确额度耗尽下每 F 新本地只读 subagent）原样通过；F 块完整；最终门通过。
- [ ] 台账与恢复点最新；路由状态/额度证据/交接/换型如实记录；未解决项/未执行项如实写入交付说明；没有把未完成写成已完成。
