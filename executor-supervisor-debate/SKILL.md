---
name: executor-supervisor-debate
description: 以 DSH Assistant（D）为唯一入口与主调度/交付者，把 Executor 干活与 Supervisor 复核组织成跨端讨论轮次：DSH 侧只保留 Executor（标准配置为 D 的下属 subagent，兼任配置为 D 本人）；Supervisor 与誊写监督默认由 Codex 侧承担（HELLO 显式 gpt-6.1-sol、high，经 DSH 宿主默认 codex-desktop 适配器与 peer_* 线程收信、同请求回信、返工复审与只读誊写复核）；仅明确证据表明 Codex 无剩余额度时，D 可直接起本地 subagent 补位（linkapi/gpt-6.1-terra、high）。覆盖 md/纯文本报告（正文与讨论区同文件，模式 A）与 .tex 等非 md 交付物（独立 .review.md，模式 B）；含 SHA-256 版本身份核对、超时续读防重发、机械门/待办、早停、F 誊写留痕与交付后追问。Use when the user wants a DSH-led Executor/Supervisor review loop, automated executor/supervisor debate on a deliverable, a review round protocol for reports/lecture notes/papers, or Codex-side supervision with quota-only local fallback coordinated by DSH Assistant.
---

# executor-supervisor-debate

**用户先联系 DSH Assistant（D）；D 主调度并对用户交付。** DSH 侧只保留 **Executor（E）**（标准配置是 D 用一次 `subagent` 创建的下属；兼任配置是 D 本人）。**Supervisor（S）** 与 **誊写监督（Scribe）** 默认由 **Codex 侧**承担：D 在默认 `codex-desktop` 适配器上用 HELLO `peer_ask` 显式传 `model: gpt-6.1-sol`、`reasoning_effort: high`，之后通过 DSH 宿主真实提供的 `peer_status`/`peer_ask`/`peer_send`/`peer_wait`/`peer_thread` 主动发信与续读。**默认 `harness` 固定为 `codex-desktop`；不得自动改用 headless `codex`；不可用或启动失败时按 `references/codex-desktop-smoke.md` 做只读诊断、留证停报，不切本地、不算额度。**仅当有明确证据表明 Codex 无剩余额度（耗尽/配额不足）**，D 才可直接用 DSH `subagent` 起本地补位：显式 `provider: linkapi`、`model: gpt-6.1-terra`、`reasoning_effort: high`（Scribe 每 F 新建、只读）。仅凭 429、限流、超时、空 wait、一般 adapter-failed、模型/档位不匹配或未知错误均不得切本地，只能续读或停报；完整判据与交接见 `references/protocol.md` §0.3。E 只在 DSH 侧执行，不调用 `peer_*`、不接触 Codex；本地补位 S/Scribe 也不使用 `peer_*`、thread_id、native_session_id 或四核。**本技能不启动完整双端调度，不反向召唤其他 Assistant，不依赖已结束会话自动唤醒。**

**本文件是共同规则；按身份读对应手册，不要只凭本文件开工：**

| 身份 | 必读 | 里面是 |
| --- | --- | --- |
| 所有人 | `references/protocol.md` | 角色/固定组/路由、分区、四元组、待办、轮次、早停、机械门、模式 B、检查表 |
| DSH Assistant（D，你） | `references/roles/assistant.md`、`references/codex-channel.md`、`references/codex-desktop-smoke.md`、`references/dispatch-template.md`、`references/models.template.yaml`、`references/channel-ledger.template.md`、`references/deliverable-requirements.md` | 开局/派活白名单、路由判据与台账、收发、版本/超时、打回、人工闸门、誊写、Scribe、交付/U 追问 |
| DSH Executor（E） | `references/roles/executor.md`、`references/deliverable-requirements.md` | 先跑再写、意图核对/文本提问卡、五项自查、先改后回帖、四元组、证据硬项 |
| Codex Supervisor（S，默认） | `references/roles/supervisor.md`、`references/codex-channel.md`、`references/deliverable-requirements.md` | 版本核对、动手优先、八类必查、直接编辑、四元组/回帖、GATE-FIX 幂等、回一条 ESD-REPLY |
| Codex Scribe（默认） | `references/roles/scribe.md`、`references/codex-channel.md`、`references/deliverable-requirements.md` | 只读、版本核对、每轮全文、七类检查、P 行/原样通过句；不改文件、不写讨论 |
| 本地补位 Supervisor（仅额度耗尽） | `references/roles/supervisor.md`、`references/protocol.md` §0.3、`references/deliverable-requirements.md` | 同独立复核/直接编辑/八类必查/四元组；由 D `subagent` 创建、`send_message` 派活、最终回复 D；不用 peer/ESD 信封 |
| 本地补位 Scribe（仅额度耗尽） | `references/roles/scribe.md`、`references/protocol.md` §0.3、`references/deliverable-requirements.md` | 每 F 新建、只读、每轮全文、七类检查、P 行/原样通过句；由 D `subagent` 创建、最终回复 D；不用 peer/ESD 信封 |
| 用户底稿 | `RULES.md` | 用户原样底稿，只读；其流程表述不是可执行路由，冲突以本技能协议为准 |

每份文档从 §0 起顺次编号，子节写 `父.子`；跨文档引用必须写「文档名 + §编号」。技能内路径均相对技能根。

## 0. 何时使用

- 用户要求把「Executor 产出 → Supervisor 独立复核并直接修改 → Executor 回应/再改」做成自动轮次，且希望由 DSH Assistant 主调度、默认由 Codex 侧提供独立 Supervisor 角色。
- 任务已有初稿或做到一半，用户要求“找另一端/Codex 独立复核”——用**兼任**配置（D 本人为 E，Supervisor 独立复核；兼任不改变默认 Codex 路由或额度耗尽时的本地补位）。
- 用户提到讨论区、回帖编号、R1/R2 轮次、早停、`.review.md`、F 誊写、交付后追问等。
- **不适用**：只想要本地子代理互相讨论（默认监督不是本地；本地补位只在明确 Codex 额度耗尽时按 `references/protocol.md` §0.3 启用）；想启动完整 Codex↔DSH 双端 C/D 调度；想反向召唤其他 Assistant；或默认 `codex-desktop` 不可用/启动失败、又无明确额度耗尽证据（此时按 `references/codex-desktop-smoke.md` 留证停报，不能自行改用 headless `codex` 或本地）。

## 1. 角色、入口与通信边界

| 角色 | 谁 / 哪里 | 默认动作 |
| --- | --- | --- |
| **DSH Assistant（D）** | 用户先联系的 DSH 主助手，本技能唯一入口、唯一调度者、唯一交付者 | 选配置、判定监督路由并留证、建组、管 DSH E、经 `peer_*` 联系默认 Codex S/Scribe（额度耗尽时经 `subagent`/`send_message` 调本地补位）、维护 `.esd` 台账/恢复点、跑机械门与待办、汇总提问、收敛后亲自誊写、向用户交付 |
| **Executor（E）** | DSH 侧执行者：标准=独立 DSH `subagent`；兼任=D 本人 | 按用户要求与 `references/roles/executor.md` 产出初稿/代码/数据/正文；回应 S 的条目、先改文件再回帖、留运行证据；不联系 Supervisor/用户，不派生 |
| **Supervisor（S，默认）** | **Codex 侧**独立复核者：同一讨论文档固定一个 peer 通道线程（原生 Codex 会话连续性按 `references/codex-channel.md` §1.1 核） | 独立审查、能改直接改、能跑自己跑；写讨论块/改交付物；每回合只回 D 一条同请求号 `ESD-REPLY` |
| **Supervisor（本地补位）** | 仅明确 Codex 额度耗尽时，D 用 DSH `subagent` 起的独立实例（`provider: linkapi`、`model: gpt-6.1-terra`、`reasoning_effort: high`） | 同一独立审查/直接编辑职责；按 `references/protocol.md` §0.3 经 `send_message` 接派活、最终回复 D；不套 peer/thread/四核/ESD 信封 |
| **誊写监督（Scribe，默认）** | **Codex 侧**独立只读复核者：每次誊写（每个 F 周期）**新开**一个 peer 线程 | 收敛且 D 誊写后通读全文，只在回信给 P 行或原样「无意见，誊写通过」；不改任何文件、不写讨论、不写 F 块 |
| **誊写监督（本地补位）** | 仅明确 Codex 额度耗尽时，每个 F 由 D 用 DSH `subagent` 新起的只读实例 | 同一只读/七类检查/P 行/原样通过职责；最终回复 D，不套 peer/thread/四核/ESD 信封 |

- **发信人与边界**：默认路线 D 用 `peer_*` 联系 Codex S/Scribe；E 不用 `peer_*`。Codex 侧不调用 `peer_*`、不创建 DSH subagent、不联系用户/其他 Assistant、不反向调度 D。按 `references/protocol.md` §0.3 的明确额度耗尽证据切本地后，D 用 `subagent` 起独立本地 S/Scribe、用 `send_message` 派活；本地 S 不由 D 自任，本地 Scribe 每 F 新建且只读。D 的 `subagent` 常规只用于标准配置首次创建 **E**（及按 §0.3 的本地补位），绝不默认用于 S/Scribe。
- **D 讨论期只做总线/门/台账**：标准配置下 D 不读正文做技术判断、不改正文/交付物、不跑计算、不替 E/S 想异议；仅允许白名单动作（见 `references/roles/assistant.md` §2）。收敛后才由 D 亲自誊写并写 `(F<n>)`；兼任时 D 可以 E 身份执行，但不得自任 Supervisor 或自审替代独立复核。
- **产物在共享文件系统**：默认 Codex 角色、本地补位角色与 D/E 共享 `<WORKDIR>`；讨论块/交付物改动直接落盘。回信/最终消息是控制/审计消息，不把整封回信或内部信封贴进正文；D 私有台账在 `.esd/` 旁车，不交付。

## 2. 铁律

1. **用户先找 D；监督默认 Codex，只有明确额度耗尽才本地补位。** 不做未经证据的本地 S/Scribe、不用旧路由、不反向召唤其他 Assistant。默认固定用 `codex-desktop` 适配器（运行前按 `peer_status` 核其可用性；不得自动改用 headless `codex`），模型 `gpt-6.1-sol`/effort `high`；可靠证据显示模型/档位不符或明确拒绝时停报，不静默换、不切本地、不算额度耗尽。只有 `references/protocol.md` §0.3 的硬额度耗尽证据才允许 D 直接起本地 `linkapi/gpt-6.1-terra/high` 补位；仅有 429/限流/超时/空 wait/一般 adapter-failed/未知错误不得切换，分类不明就停。
2. **一个讨论文档 = 一组固定角色。** 标准配置只有一个 DSH E（一次 `subagent`，此后 `send_message` 续接；重建须同时满足 `references/roles/assistant.md` 与 `references/protocol.md` §0.1.1 三条件并留痕）。默认路线 Supervisor 从 R1 到收敛、返工、GATE-FIX、交付后 U 追问复用同一 Codex 通道线程（原生会话连续性按 `references/codex-channel.md` §1.1 核）；Scribe 每个 `(F<n>)` 周期新开。额度耗尽时旧 Codex 线程完成安全交接后记 `QUOTA-HANDED-OVER` 不再续用，由本地 Supervisor 接续；Scribe 每 F 新建。新文档按内容谱系判别，重新建组；不得让两个同角色实例同时活跃。
3. **严格串行、先验收再下一棒。** 同一时刻只有一个角色能改共享工作区；D 发请求后等该角色完成并验收，才派下一棒。不在 S 未验收前让 E 改，不在 E 未回帖前让 S 下一轮；默认路线同一线程同一时刻只有一个未决 `REQUEST-ID`，本地路线同实例同一时刻只有一个在途消息；Scribe 只读复核不与 E/S 并发写稿。
4. **派活只填槽。** 只给：路径、身份/轮次/请求号（本地路线用实例名与消息编号）、先读、编号与格式、权限边界、用户原话逐字、版本与文件；**不抄待办、不总结历史、不暗示答案、不替对端评价**。S 消息不透露“D 就是 E”或配置；Scribe 消息不复述 S 的结论、不附整改清单、不说应该通过。
5. **动手优先、先跑再写、如实留痕。** S 能改直接改、能跑自己跑，首轮也动手；E 默认方案+验证。`跑了 <命令> → <产物>` 只用于真实执行；未执行/失败/阻塞如实写。客观事实（数据、误差、运行产物、贡献归属）不得偷改。
6. **每次请求/回信绑定并核版本。** 默认路线一个 `REQUEST-ID` 只 `peer_send` 一次，一请求一回合一条同号 `ESD-REPLY`；本地路线用 `subagent` 返回/`list_agents`/消息编号绑定实例与派活。两条路线都由 D 核版本、逐文件 SHA-256、`VERSION-ID` 与磁盘实测后才验收；超时/空返回只续读，不重发。默认路线只有满足通道手册 §6.4 条件（并获用户裁决）才重建线程；额度耗尽按 §0.3 交接切本地；本地实例连续三次异常中断后须先确认旧实例已停写且写权唯一，任一不明即停报，再按 §0.3 换实例并改 `iop-model/glm-5.3/high`。台账/恢复点是唯一恢复源。
7. **早停与 F 签序不可省。** 早停须 S 零新条目零改动 + 待办空 + 验证摘要≥3项 + E 写 `> (Rn)[Executor] 接受，无异议`。交付顺序：早停/E 接受 → 机械门/待办 → D 誊写 → 新 Scribe 原样通过 → F 块 → `.bodyhash` 重置/最终双门 → 用户交付。任何一环未签只能报未完成/未签。
8. **`RULES.md` 保持原字节只读**；不得改写用户底稿。其旧流程表述由本技能协议覆盖。

## 3. 两种配置

| 配置 | Executor | Supervisor / Scribe | 何时用 |
| --- | --- | --- | --- |
| **标准**（默认推荐） | D 用一次 `subagent` 创建独立 DSH E，按 `roles.executor` 链选模型；后续只 `send_message` 同 E | 默认 Codex：S 固定一个通道线程（`thread_id`≠原生会话，连续性按 §1.1 核）、Scribe 每 F 新开；明确额度耗尽时按 `references/protocol.md` §0.3 改本地独立 subagent 补位（S 接续，Scribe 每 F 新建只读） | 开工前就决定要讨论 |
| **兼任** | **D 本人**按 `references/roles/executor.md` 工作，无 E 实例、不发 E 派活 | 默认/本地补位同标准；S 与 Scribe 仍完整独立，不得由 D 自任或自审 | 任务已完成/进行中才发现值得讨论 |

兼任差异仅六点（详见 `references/protocol.md` §0.2.2）：D 可直接改已有产物、可直接向用户弹卡、机械门/人工闸门由 D 自审并贴原文入台账、S 侧统一配对表述且不知对面是 D、`roles.executor` 不生效、S/Scribe 默认 Codex（额度耗尽按 §0.3 本地补位）且不得反向调度。**兼任不减少独立复核。** 中途不换配置；配置、初始监督路由与额度证据记入台账与讨论文档开头/首个派活。

## 4. 文档结构与两种模式

**模式 A（md/纯文本，正文与讨论同文件）**：

```markdown
<!-- 正文区：E 与获授权 S 可修改；收敛后 D 誊写 -->
...

<!-- ═══ 正文结束 ═══ -->

<!-- ▼ 待办视图：派生快照，可整体替换，非历史 ▼ -->
（D 用 derive_pending.ps1 输出替换；不手改历史来修待办）
<!-- ▲ 待办视图结束 ▲ -->

## (R1)[Supervisor]
### S1.1
...
> (R2)[Executor->Supervisor] E2.1
**异议**：…
**依据**：…
**改动**：改了 report.md:42-48 …（或 `跑了 … → …` / `未改动，理由：…；阻塞：…`）
**结论**：成立 | 部分成立 | 不成立 | 未决
```

E 初稿只写正文 + `<!-- ═══ 正文结束 ═══ -->`（不写 R1/讨论/待办）；R1 与讨论区首块由 S 写，D 随后维护待办快照块。仅一条正文结束栅栏；正文区由 E 或获授权的 S 修改；收敛后由 D 誊写；讨论历史 append-only（三处例外：V8 原样搬块、作者本轮内删自己刚写块、D 每五轮仅折叠全关闭旧轮，见 `references/protocol.md` §1.3）。待办是派生视图，不是状态机。

**模式 B（`.tex` 等非 md 交付物，独立 `.review.md`）**：讨论文档为 `<交付物名>.review.md`（如 `main.tex` → `main.review.md`），由 **S 在 R1 创建**；顶部放待办栅栏块，其后 `## (R1)[Supervisor]`；无正文区/正文结束栅栏。交付物本体在外部文件；全部按 `.tex` 行号/章节引用与登记；哈希门加 `-Deliverable`；Scribe 同时读交付物与 review.md；`(F<n>)` 追加在 review.md 末尾，绝不写入 `.tex`。其他二进制格式（docx/pdf/pptx 等）停下问用户，不硬套。详见 `references/protocol.md` §12。

**讨论块/回帖契约**（机械门按此解析，不改原脚本合约）：条目 `### S<n>.x`/`### E<n>.x`；回帖只认行首 `> (R<n>)[Supervisor] S<n>.x` 与 `> (R<n>)[Executor->Supervisor] E<n>.x`；回帖原地紧跟条目、在下一个 1–3 级标题前。四元组 `异议/依据/改动/结论`；结论只认 `成立/部分成立/不成立/未决`；合法控制记录仅 `> (Rn)[Executor] 接受，无异议` 与 `> (Rn)[Assistant] 位置纠错：…`。`(U<n>)[User]` 用户追问、`(F<n>)[Assistant]` 誊写记录不占 R、不进待办。E 负责正文/产物，S（Codex 默认或本地补位）是 trusted editor 可改正文/代码/数据记录并登记；具体权限与格式见 `references/protocol.md` §1–§6。

## 5. 跨端执行流程（D 视角）

1. **预检、路由判定与建账**：确认用户目标、交付物路径、模式。`peer_status` 查默认 `codex-desktop` 适配器是否可用及其能力（`available`/`command`/`version`/`models`/`context`；不得因 headless `codex` 也 available 就自动改用 `codex`；不可用或启动失败按 `references/codex-desktop-smoke.md` 只读诊断、留证停报），`list_subagent_models` 核 E/本地补位的实际可用模型；记 model/effort/context 能力到台账 §2A。默认监督要求 `gpt-6.1-sol` + `high`；可靠证据显示不符或明确拒绝时属路由配置失败，停报用户（不静默换、不切本地、不算额度耗尽）。**只有**原始 `role:error.text`/`thread.lastError`/工具错误原文含 `references/protocol.md` §0.3 的明确额度耗尽证据时，才可起步本地补位（`QUOTA-EXHAUSTED`）；超时/空 wait/仅有 429/限流/一般 adapter-failed/未知错误不是额度证据。建旁车 `<DOC>.esd/`（`<DOC>` 即讨论文档：模式 A 如 `report.md.esd/`；模式 B 讨论文档为 `report.review.md`，旁车为 `report.review.md.esd/`），按 `references/channel-ledger.template.md` 记任务、配置、路由证据、受控集、恢复点。写请求前先读对应模板。
2. **建组**：标准配置按 `references/dispatch-template.md` §2.1 用 `subagent` 拉起唯一 E，发首次任务（用户原话逐字、先读、交付物、边界）；E 按 `references/roles/executor.md` 先跑再写，产出初稿/代码/数据与证据。模式 A E 只写正文+栅栏；模式 B E 先产出交付物（不建 review.md）。兼任配置 D 按 E 手册直接完成初稿。模式 A 初稿验收后 D 建 `.bodyhash` 初始基线（`-UpdateHash -StrictWork`）。
3. **HELLO 建 S 线程（默认 Codex 路线）**：按 `references/dispatch-template.md` §3.1 用 `peer_ask` 发 HELLO（`harness: "codex-desktop"`；禁止自动改用 `codex`；`INPUT-VERSION: none`、不改文件；**显式传 `model: gpt-6.1-sol`、`reasoning_effort: high`**，**不传 `context.resume`/`resumeSessionId`**）；核 READY 的完整信封（含 `REQUEST-ID`、`ROLE`、`TASK-ID`、`ROUND`、`REPLY-TO` 等必填字段；缺任一即信封不完整，不得 `ACCEPTED`、不得进入正式工作）与角色/任务号/请求号，并**先过会话身份硬门**：`reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`，否则即 `SESSION-UNVERIFIED`/`SESSION-BROKEN`，该线程不得投入工作；再核请求 model/effort 与可独立核实的实际值（实际模型/档位无证据记未知，不替代 sessionId 硬门）；可靠证据显示不符或明确拒绝时停报（不静默换、不切本地、不算额度耗尽）。记 `thread_id`、`harness`、请求模型/effort；实际模型和档位无独立证据时记未知；READY 后按 `references/codex-channel.md` §1.1 取该回合 `assistant.meta.sessionId`（`reply.meta.sessionId`/`session.id`）与 `thread.remoteSessionId` 互核，非空且一致才记 `native_session_id` 基线，缺失/不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN`，该线程不得投入工作（停手报用户，经裁决按 §6.4 处理；非额度证据不切本地）。HELLO 若返回明确额度耗尽证据，按 `references/protocol.md` §0.3 记 `QUOTA-EXHAUSTED` 并直接起本地补位；纯超时则先 `peer_thread list`（最多 200 条、按创建时间倒序可能截断）按标题唯一请求号找回；**未命中不证明不存在，不得据此重建/重发或再 `peer_ask`，只能停手留台账报用户**。正式工作不再用 `peer_ask`。
4. **R1**：D 用 `version_id.ps1` 算受控集版本，按 `references/dispatch-template.md` §3.2 组织 `REVIEW` 请求，默认路线先按通道手册 §6.2 过四核（其中“上一回合”为 HELLO 的 READY 终态），再 `peer_send` 一次给 S；记 `message.seq`，首游标 = `seq+1`；`peer_wait` 至 `<=300s` 一段；空返回不改游标，用 `next_cursor` 原样续读。S 读文档/证据，按八类必查，能改/跑就动手并写 R1 首块（模式 A 在栅栏后追加；模式 B 建 review.md），只回一条 `ESD-REPLY`。D 收信后核信封/版本/磁盘 → 验收 → 跑门与待办；模式 B 在此时用当前 `.tex` 建立首个 `.bodyhash`（无旧基线用 `-UpdateHash -StrictWork -Deliverable`；先确认 R1 改动已登记）；已有基线且正文/交付物有合法登记改动时用 `-UpdateHash -ConfirmRegistered` 重置。正式复核请求的版本核对与收信流程同 `references/dispatch-template.md` §3.3 与 `references/codex-channel.md` §4–§6。**若起步即按 §0.3 走本地补位**：无 HELLO/`peer_*`/四核/ESD 信封；D 用 `subagent` 起独立本地 S，经 `send_message` 发 R1 派活（路径、身份、先读、编号格式、权限、用户原话、版本与文件），用实例名/描述/`list_agents` 与实际消息编号作身份/终态证据；按同一 §3.2 职责产出，D 验磁盘/版本/门后记入台账。
5. **交替轮次**：默认路线 D 按待办/条目把 S 块交回同一 E（`references/dispatch-template.md` §2.2 `send_message`）；E 先改文件再在原条目下回帖；D 验收后把 E 的回帖交回同一 S 线程新 `REVIEW`（`references/dispatch-template.md` §3.3），直到关闭或到 `max_round`（默认 5；打回同轮同角色最多 5 次）。本地补位路线把请求通过 `send_message` 发给原本地 S 实例；中断打回同一实例，累计连续三次异常中断后须确认旧实例已停写且写权唯一，任一不明即停报，才按 §0.3 换实例并改 `iop-model/glm-5.3/high`，记台账。每轮收尾 D 跑 `check_contract.ps1 -StrictWork`（模式 B 加 `-Deliverable`）与 `derive_pending.ps1`，刷新待办并留档。默认路线每回合终态后及每次 `peer_send` 前按 `references/codex-channel.md` §1.1 核原生会话连续性（该回合 `assistant.meta.sessionId` 与 `thread.remoteSessionId` 均等于台账 `native_session_id` 基线），缺失/不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 阻塞；本地路线不套 peer/thread/native/四核。严格串行，不并发。
6. **早停与接受**：S 本轮零新条目零改动、待办空、回信验证摘要≥3项、D 验门后，按 `references/dispatch-template.md` §2.4 发 E 核实；E 确认后只在讨论末尾写 `> (Rn)[Executor] 接受，无异议` 并回 D。兼任时 D 自审并贴命令/退出码/输出入台账，E 接受仍以该记录表达。未收敛到上限就停报用户，不宣布收敛。
7. **D 誊写**：达到早停+接受+门/闸门后，D 才通读并亲自誊写：模式 A 只改正文区；模式 B 只改 `.tex`；保留客观事实，结论开篇、物理语言、口径统一、忘掉错误；实质问题退回原角色组返工（必要时新 R 轮、重走早停），不自行压下。
8. **新 Scribe 复核**：D 重算版本。**默认 Codex 路线**：**新开** Scribe 线程（HELLO `peer_ask` 使用 `harness: "codex-desktop"` 并显式 `model: gpt-6.1-sol`、`reasoning_effort: high`，不传 `context.resume`；**回信到达即核**完整 `ESD-REPLY` 信封（含 `TASK-ID`/`ROUND`/`REPLY-TO` 等必填字段；缺任一不得 `ACCEPTED`）与 `reply.meta.sessionId` 非空且等于 `thread.remoteSessionId`，通过才按通道手册 §1.1 建 `native_session_id` 基线），按 `references/dispatch-template.md` §4.2 并在发前按通道手册 §6.2 过四核（未明只续读），发 `SCRIBE-REVIEW`（不透露 S 结论/整改清单）；Scribe 只读、每轮重读全文，只回 P 行或原样「无意见，誊写通过」；每回合终态后及每次 `peer_send` 前同样按 §1.1 核原生会话连续性。**本地补位路线**：每个 F 由 D 用 `subagent` 新起独立只读本地 Scribe（`provider: linkapi`、`model: gpt-6.1-terra`、`reasoning_effort: high`；不传 peer/thread/ESD 信封），经 `send_message` 送检，用实例/消息可读证据核终态；D 逐条处理 P；纯文字/格式 D 改，实质退回原组；同一 P 最多 5 轮、总送检≤5；复送同线程新请求 `SCRIBE-RECHECK`（默认 Codex）或原本地 Scribe 实例的新派活消息（本地），每次重算版本。Scribe 通过 ≠ 免机械门。
9. **F 块、哈希重置与交付**：Scribe 原样通过后，在讨论文档末尾追加 `## (F<n>)[Assistant] 正文誊写`（范围、行数旧→新、客观事实保留/移动、Scribe 轮数、最终结论）；不改历史。先普通检查（预期仅 V5）→ `-UpdateHash -ConfirmRegistered -StrictWork`（模式 B 加 `-Deliverable`）→ 最终普通检查 + `derive_pending` 全过（结构/哈希/待办空）→ `version_id.ps1` 最终逐文件哈希/`VERSION-ID` 记台账与恢复点 → 向用户交付（最终稿/文件、核心结论、验证/门/哈希摘要、未解决/未执行限制）。交付时记明监督路由（Codex 默认或本地补位状态）；交付后保留线程/本地实例与台账接 `(U<n>)` 追问。
10. **U 追问/派生**：用户中途或交付后的追问由 D 用 `(U<n>)[User]` 记原话并回传原组；不占 R、不进待办。实质改动按新要求重开 R 轮、重收敛、重走誊写并**新开** Scribe（默认新 Codex 线程；本地补位每 F 新建；旧 F 不删、新 F 追加）。派生新文档重新建组；原文档派生修订沿用原 S/E（默认原线程/原本地实例）并核对当前版本。

**版本身份**：`VERSION-ID` 是受控文件集的复合 SHA-256（逐文件原始字节 SHA-256+字节数按路径序数排序拼装再哈希），由 `scripts/version_id.ps1` 计算；与 `check_contract.ps1` 的 `.bodyhash` 正文/交付物基线相互独立，都要过。请求带 `INPUT-VERSION`/`INPUT-FILES`，回信带 `INPUT-VERSION`/`OUTPUT-VERSION`/`OUTPUT-FILES`；D 收到先核信封、再重算版本、后读正文；不一致即 `CONFLICT`，不据旧版/错版推进。详见 `references/codex-channel.md` §3–§4。

**超时续读与防重复**：默认 Codex 路线一个请求只发一次；`peer_wait` 空返回/超时不是失败，不重发同一请求、不新建同角色线程重跑。D 从 `.esd/channel.md` 恢复 `thread_id`/`after`/已归档 seq，`peer_thread get` 或 `peer_wait` 续读；正式请求首游标为请求消息 `seq+1`，之后 `next_cursor` 原样；重复回信只认第一条合规并验收的，其余 `DUPLICATE` 归档不重复应用。**每次 `peer_send`（含 `REVIEW`、`SCRIBE-REVIEW`、S 的 `GATE-FIX`、Scribe 的 `SCRIBE-RECHECK`）前必须按通道手册 §6.2 过四核：原生终态、无在途写入、版本、写权；任一未明只续读，不能发新请求也不能重发。** 旧线程续用与业务验收还须按 `references/codex-channel.md` §1.1 核原生会话连续性（终态后该回合 `assistant.meta.sessionId`/`thread.remoteSessionId` 等于台账 `native_session_id` 基线，发信前再核 `thread.remoteSessionId`），缺失或不一致即 `SESSION-UNVERIFIED`/`SESSION-BROKEN` 阻塞，不得验收该回信或发下一棒。**经用户裁决后按 §6.4 重建时另做“重建安全核验”（安全四项：旧回合原生终态、无在途写入、版本、写权，沿用四核证据标准），不是 §6.2 四核全过，不要求原生会话连续性成立**；四项全过才隔离重建，未获用户裁决不得重建；旧回信永不验收。回合终态证据（上一请求最终 `assistant` 消息，含不合规回信；或 `role:error`/线程 `failed/closed`）与业务验收分开；誊写监督的补正/复送只用 `SCRIBE-RECHECK`，不用 `GATE-FIX`。磁盘已变但无回信记 `PARTIAL-WORK`：旧 `INPUT-VERSION` 签失效，须先确认终态、无在途并本地核明变更归属，冻结当前实测版本为新补正输入后重过四核；全过才发新号补正（Supervisor 用 `GATE-FIX`；Scribe 只读，磁盘变更无合法归属即停），归属不明/未冻结不发送，不重做已完成工作；线程 `failed/closed` 或连续三次传输错误才按通道手册 §6.4 重建（HELLO list 未命中不算）并留旧线程/当前版本。**Codex 明确额度耗尽时按 `references/protocol.md` §0.3 做中途安全确认（旧回合原生终态、无在途写入、版本、写权）并冻结交接，旧线程记 `QUOTA-HANDED-OVER`，D 起本地补位；不走 §6.4 重建、不回切旧线程、不验收旧回信。** 本地补位路线按 §0.3：不套 peer/四核/连续性/ESD 信封；用 `subagent`/`list_agents`/`send_message` 的实际可读证据；本地连续三次异常中断后须确认旧实例已停写且写权唯一，任一不明即停报，才换实例并改 `iop-model/glm-5.3/high`。到 `reply_budget_seconds`（默认 3600）仍挂起就停报用户，不擅自跳过该轮。**没有任何自动唤醒；每回合都由 D 主动发信/派活。**

## 6. 机械门与脚本（每轮必跑）

脚本保持原契约；`scripts/version_id.ps1` 只做版本身份，不属于 V1–V11 门；路由（Codex 默认或本地补位）不改变门与哈希合约。Windows PowerShell 5.1 用 `-ExecutionPolicy Bypass`（等价已授权环境亦可）；D 在 `.esd/gates/` 保存每条命令、退出码与完整输出。

```powershell
$skill = '<技能根>'
# 模式 A：E 初稿后建基线 / 合法改动登记后重置
powershell -NoProfile -ExecutionPolicy Bypass -File "$skill\scripts\check_contract.ps1" -Doc '<DOC>' -UpdateHash -StrictWork
powershell -NoProfile -ExecutionPolicy Bypass -File "$skill\scripts\check_contract.ps1" -Doc '<DOC>' -UpdateHash -ConfirmRegistered -StrictWork
# 每轮普通检查 / 收尾
powershell -NoProfile -ExecutionPolicy Bypass -File "$skill\scripts\check_contract.ps1" -Doc '<DOC>' -StrictWork
# 待办视图（D 把输出替换进栅栏块）
powershell -NoProfile -ExecutionPolicy Bypass -File "$skill\scripts\derive_pending.ps1" -Doc '<DOC>'
# 模式 B：加交付物（review 为 DOC，.tex 为 Deliverable）
powershell -NoProfile -ExecutionPolicy Bypass -File "$skill\scripts\check_contract.ps1" -Doc '<DOC>' -Deliverable '<DELIV>' -StrictWork
# 跨端版本（受控集，可多文件）
powershell -NoProfile -ExecutionPolicy Bypass -File "$skill\scripts\version_id.ps1" -Root '<WORKDIR>' -Path '<DOC>'
```

- **V1–V11**：V1 四元组缺字段；V2 结论非法；V3 最新块非成立且讨论已推进；V4 改动无归属；V5 正文/交付物哈希与 `.bodyhash` 不符；V6 未改动无理由；V7 `(R1-3)` 子编号；V8 回帖不在条目区间；V9 非法回帖标签；V10 `-StrictWork` 未改动缺三类阻塞之一；V11 同角色在同一条目连写两块。定义与生命周期见 `references/protocol.md` §8；门不判物理/代码/数据内容对错，也不判路由证据。**V3 是开放条目提醒而非格式打回**：若一轮只有 V3，D 记录待办、照常交下一棒；未关闭前不得早停/交付，直到后续块写「成立」。
- **`.bodyhash` 只由 `-UpdateHash` 写**；结构违规时拒绝（包括开放条目的 V3）；旧基线不符且未给 `-ConfirmRegistered` 会拒绝并报 V5；不得手改/删除绕过。若合法正文改动时尚有开放条目，V3 会使基线暂时无法重置：记“待重登记”，继续交替至所有条目以「成立」关闭，再用 `-UpdateHash -ConfirmRegistered` 一次重置；期间普通检查可能同时报 V3 与 V5（预期），未登记改动仍按版本冲突处理。模式 B 的 `.bodyhash` 是 `<review>.md.bodyhash`，存的是 `.tex` 哈希。
- **门过 ≠ 可交付**：还需人工闸门（角色/编号、轮次、四元组/改动、早停、U 块、版本/哈希、誊写/Scribe）与 Scribe 原样通过；D 不得只凭 exit 0 交付。

## 7. 异常与恢复（速查）

- **默认 `codex-desktop` 不可用/启动失败 / 误用 headless `codex` / HELLO 被拒 / 串线 / 越权 / 模型档位不符**：先按 `references/protocol.md` §0.3 分类：只有原始错误文本是明确额度耗尽证据时，起步阶段按该节记 `QUOTA-EXHAUSTED` 起本地补位；其他（无可用、被拒、串线、超时、仅有 429/限流、一般 adapter-failed、可靠证据显示模型档位不符、未知）一律停、记录并报用户，**不切本地、不用旧路由、不自动改用 headless `codex`、不把交互式桌面历史会话当无人值守角色**。启动失败须保留 `harness`、`command`/`version`、报错原文、`thread_id`/`remoteSessionId`、时间，按 `references/codex-desktop-smoke.md` 只读定位；rollout 文件出现不等于回信/READY，不验收。越权回信/本地越权消息不验收，保留证据，必要时按通道手册 §6.4 经用户裁决重建干净线程/实例。
- **版本不符/回信字段不全/多个信封**：默认 Codex 路线按通道手册 §6.2/§7：置 `CONFLICT` 或未验收，保留现场，不静默覆盖；先确认原生终态与无在途写入，磁盘未变则四核全过后同线程新号补正（Supervisor 用 `GATE-FIX`；Scribe 用 `SCRIBE-RECHECK`）；磁盘已变则旧签失效，本地核明归属并冻结当前实测为新补正输入、重过四核，全过才发新号补正（同 ROUND、`REPLY-TO=被补正请求`）；归属不明/越权/未明只续读或停止，不发送、不验收、不重做已完成工作。**本地补位路线**按 `references/protocol.md` §0.3 用 `send_message` 派活并核版本/磁盘/写权：磁盘变化仅可来自当前授权写者；归属不明、版本冲突或本地 Scribe 回合有任何变更即停报，不要求 peer 四核或 ESD 信封。
- **超时/中断/上下文丢失**：先读 `.esd/channel.md`、恢复点与 §2A 路由状态。**默认 Codex 路线**：读 `peer_thread get`/`peer_wait` 只续读，不重发；需发新请求时先按通道手册 §6.2 过四核（原生终态/无在途写入/版本/写权），任一未明只续读；HELLO 的 `peer_thread list` 未命中不证明不存在，不能据此重建/重开；须按通道手册 §1.1 核 `native_session_id`，缺失/改变按阻塞处理；经用户裁决后按 §6.4 重建安全核验（旧回合终态、无在途写入、版本、写权；不是 §6.2 四核全过，不要求原生会话连续性成立），四项全过才可按 §6.4 重建并建新基线；**Codex 明确额度耗尽**改按 §0.3 中途切换（安全四项+冻结交接，旧线程 `QUOTA-HANDED-OVER`，不回旧线程、不走 §6.4 重建）。DSH E 先 `list_agents` 按描述找回并用 `send_message` 续接；只有 `references/protocol.md` §0.1.1 三条件齐备才重建。**本地补位路线**：用原本地实例名/描述、`list_agents` 可读状态与消息记录找回，经 `send_message` 续接；同轮中断=门没过打回同一实例；累计连续三次异常中断后须确认旧实例已停写且写权唯一，任一不明即停报，才按 §0.3 换新实例、交接进度/版本/已写内容并改 `iop-model/glm-5.3/high`；不套 peer/四核/ESD 信封；旧实例是否停写或写权是否唯一不可核实时停报。恢复点至少写：任务号、文档、模式/配置、监督路由状态与证据、版本状态、轮次/待决请求号（或本地实例名/消息号）、线程 ID/本地实例、游标、已读 seq 范围（或本地消息记录）、最新文件哈希、`.bodyhash` 状态、最新门输出路径、最近中断计数/是否换型、下一步。
- **NEED-INPUT/BLOCKED**：停在该轮，D 汇总向用户提问；用户回答原话回传原角色（默认 Codex：Supervisor 用 `REVIEW`、Scribe 用 `SCRIBE-RECHECK`，`REPLY-TO=阻塞请求`；本地补位：`send_message` 给原实例；E：`send_message` 给原 E）；不代答、不跳过、不伪造运行；无审批/无权限记环境阻塞。S/Scribe（两种路线）都不能自行弹卡或联系用户。
- **打回超限/到轮次上限**：停报用户，给分歧点、双方理由、当前文件/版本、下一步选项；不自行收敛/不交付未收敛稿。
- **交付后 `(U<n>)`**：默认路线复用原 S 线程/E；本地补位复用原本地 S 实例/E；需改动则重开 R 轮、重走早停、誊写与新 Scribe（默认新 Codex 线程；本地每 F 新实例；旧 F 不删、新 F 追加）；仅解释也核当前版本并留台账。

## 8. `RULES.md` 与技能文件

- `RULES.md` 是用户原样底稿，**保持原字节、只读**；它描述的用户交付理念与客观事实保护继续遵守，但其中“本地唤醒/旧角色”的流程表述一律由 `references/protocol.md` 与 `references/roles/assistant.md` 覆盖，不是可执行路由，也不得据此绕过监督路由判据。
- `agents/openai.yaml` 只是入口提示；执行以本文件与 `references/` 为准。`references/models.template.yaml` 只放默认配型/偏好，运行前必须按宿主真实返回核对（默认监督 `gpt-6.1-sol`/`high`，本地补位 `linkapi`/`gpt-6.1-terra`/`high`，E 链按实际可见模型）；任何真实线程/会话 ID、本机账号或绝对路径只进本次任务 `.esd` 台账，不进技能。
- **默认 Codex 路线：通道线程 ≠ 原生会话**：固定 `thread_id` 不等于角色原生 Codex 会话连续；`native_session_id` 以工具返回的 `assistant.meta.sessionId` 与 `thread.remoteSessionId` 互核为准，HELLO 不传 `context.resume`/`resumeSessionId`；`role:error` 无 `sessionId` 不能当连续性证据。完整规则见 `references/codex-channel.md` §1.1。**本地补位路线不使用 `thread_id`/`native_session_id`/四核**，实例身份与终态以 `subagent`/`list_agents`/实际消息的 DSH 可读证据为准，不可见字段写未知，不编造。
- 用户是最终裁决者；任何角色不得替用户做实质取舍。交付前请逐项核对 `references/roles/assistant.md` §11 自查表与 `references/protocol.md` §13。
