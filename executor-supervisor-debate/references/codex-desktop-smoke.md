# codex-desktop 本地只读预检（烟测；不建线程、不耗额度）

本文件给 D 在启动默认 `codex-desktop` 路线前（或失败诊断时）做**本地只读预检**用。它检查 Windows `codex.exe`、Code Mode helper、代理环境与宿主插件重载后的可见状态；**不创建线程、不发送回合、不调用 `peer_ask`（含 HELLO）/`peer_send`/`peer_wait`、不调用付费模型、不读/写项目文件、不读取会话正文或私有推理**。所有步骤记录实际返回值；不要照抄示例中的路径、版本、模型列表或线程 ID。

## 0. 边界与留证

- **仅允许**：只读 `peer_status`、必要的文件/环境只读检查、`--version`/`--help` 与（获准时的）`initialize`/`model/list`。**禁止**为烟测调用 `peer_ask`（含 HELLO）、`peer_send`、`peer_wait`；也不得直接向 app-server 发 `thread/start`、`thread/resume`、`turn/start` 或任何 prompt。`peer_thread` 等其它 `peer_*` 工具也不在本预检中使用。
- 不把代理 URL 的用户名/口令、环境变量全量值、API key、session 内容打进台账；代理只记“变量名 + 是否设置 + 主机端口（脱敏）”。
- 不修改 PATH、不改/替换 `codex.exe`/`codex.cmd`/helper、不写插件或配置文件、不杀进程/重启宿主。仅“重载”步骤涉及宿主已有的插件启停接口，且须满足 §5 的条件。
- 每一步保存：时间、操作者、命令/工具名、关键返回字段、失败原文。失败分类按 §7；不确定写未知并停报。

## 0.1 本地只读预检与正式 HELLO 最小握手

- **本地只读预检（本文件 §1–§8）**：不调用 `peer_ask`、不建线程、不发回合、不消耗模型额度；只做 `peer_status` 与 §2–§6 的只读检查。它只回答“本地环境/适配器是否具备进入正式流程的条件”，产出 `SMOKE-PASS`/`FAIL`/`UNKNOWN`；`SMOKE-PASS` 不等于正式角色的 `READY`。
- **正式 HELLO 最小握手**：按 `references/codex-channel.md` §1、§2.1 发正式 `peer_ask`，会创建通道线程并消耗一个模型回合，**不属于零成本烟测**。HELLO 必须显式传 `harness: "codex-desktop"`、`model`、`reasoning_effort`；回信必须是完整 `ESD-REPLY` 信封，至少包含 `REQUEST-ID`、`ROLE`、`TASK-ID`、`ROUND`、`REPLY-TO`、`STATUS: READY` 与版本/输出字段（取值按 §3 模板）。缺任一必填字段即信封不完整，不得 `ACCEPTED`、不得进入正式工作；`reply.meta.sessionId` 非空且等于 `thread.remoteSessionId` 是通过的必要条件，但不能替代信封检查。正式 HELLO 的失败按 `references/codex-channel.md` §0.4/§7 留证停报，不重发。

## 1. `peer_status` 预检（必需）

调用只读 `peer_status`，在返回的适配器清单中找到 `codex-desktop` 条目（例如 `adapters["codex-desktop"]`，以实际结构为准）并逐项记录：

| 字段 | 期望/判读 |
|---|---|
| `available` | 必须为 `true`；`false` 即默认 harness 不可用，停报（不切 headless `codex`、不切本地） |
| `command` | 指向本机存在的 Windows 可执行文件（例如 npm 目录的 `codex.EXE`，路径按实际） |
| `version` | 记录实际版本；若与其它位置版本不一致，两值并列记录，不擅自认定哪个正确 |
| `models` | 记录实际列表；缺目标模型只记**配置线索/未知**，不单独判不可用或停报；真实可用性依据受控正式回合结果或明确拒绝等实际证据，不把静态列表当唯一准入依据 |
| `reasoningEfforts` | 记录是否含 `high`（及默认值）；缺 `high` 只记**配置线索/未知**，不单独判不可用或停报 |
| `context` | 至少 `cwd`、`files`、`resume` 为 true；`addDirs` 等按实际 |
| `notes` | 仅作线索，不能替代实测字段 |

同时确认 `codex`（headless）条目即使 `available: true` 也**不得**用于替代 `codex-desktop`；不要因为 `codex-desktop` 失败就改传 `harness: "codex"`。

## 2. Windows `codex.exe` 只读检查

在 PowerShell 中执行（只读；路径不写死）：

```powershell
# 1) 当前命中的可执行文件与 shim（只看，不改）
Get-Command codex.exe, codex.cmd -ErrorAction SilentlyContinue |
  Select-Object Name, Source, CommandType
$exe = (Get-Command codex.exe -ErrorAction SilentlyContinue).Source
if ($exe) {
  Get-Item -LiteralPath $exe | Select-Object FullName, Length, LastWriteTime, LinkType, Target
  & $exe --version
}
```

预期可见：`Name=codex.exe`、`Source` 为实际路径；文件可读、是原生可执行文件；`--version` 退出码 0 且打印类似 `codex-cli <版本>`（版本按实际记录）。若只命中 `codex.cmd`，记录 shim 路径与内容摘要，不改写 shim；若 `codex.exe` 不存在或 `--version` 非 0，按 §7 归类，不下载/安装、不改 PATH、不通过 headless `codex` 绕过。

## 3. Code Mode helper 检查

```powershell
$roots = @()
if ($env:CODEX_MANAGED_PACKAGE_ROOT) { $roots += $env:CODEX_MANAGED_PACKAGE_ROOT }
if ($env:APPDATA) { $roots += (Join-Path $env:APPDATA 'npm') }
foreach ($r in $roots | Select-Object -Unique) {
  if (Test-Path -LiteralPath $r) {
    Get-ChildItem -LiteralPath $r -Filter 'codex-code-mode-host.exe' -Recurse -ErrorAction SilentlyContinue |
      Select-Object FullName, Length, LastWriteTime, LinkType, Target
  }
}
```

预期可见：至少命中 `codex-code-mode-host.exe`（常见于 npm 目录或 `node_modules\@openai\codex...\vendor\...\bin`；可能是硬链，`LinkType`/`Target` 如实记录）。若缺失、不可读或 Code Mode 报 “helper was not found / Code Mode is unavailable”，记为环境/配置失败并停报；**不要**临时复制/安装二进制或改用别的 harness 掩盖。

## 4. 代理环境只读核对

```powershell
foreach ($n in 'HTTP_PROXY','HTTPS_PROXY','http_proxy','https_proxy') {
  $v = [Environment]::GetEnvironmentVariable($n)
  if ($v) {
    $u = [Uri]$v
    [pscustomobject]@{ Name = $n; Set = $true; Host = $u.Host; Port = $u.Port }
  } else {
    [pscustomobject]@{ Name = $n; Set = $false }
  }
}
```

记录哪些变量已设置、代理主机/端口（不打印 userinfo）。若未设置，记录“由适配器子进程默认值提供”（若可只读查看 `dsh-peer` 适配器源码：核 `startClient` 是否注入 `CODEX_MANAGED_PACKAGE_ROOT` 与代理默认值；不要改文件）。代理不可达通常表现为 `request timed out`/传输错误：按环境失败处理，不判额度、不自动换 harness；不要用大请求去“测通”。

## 5. 插件状态与获准重载

1. 只读列插件（例如 `plugin_manager action="list_plugins"`），记录 `dsh-peer`（常见 id `include:dsh-peer`，以实际为准）是否启用。仅此一步不需要重载。
2. **只有在 D/用户明确授权维护宿主、且当前没有任何正式回合/线程在途时**，才可调用宿主支持的启停接口做一次重载：`set_plugin target=<实际id> enabled=false`，再 `enabled=true`；重载前后各调用一次 `peer_status`。
3. 预期：重载后 `codex-desktop.available` 仍为 true，`command`/`version` 与重载前一致；不新增线程；已有线程列表不变。把前后差异与错误原文记入台账。
4. 未获授权、正在途或重载失败：不执行/立即停止，只记录现状并报用户；不重启宿主、不编辑配置文件、不杀进程。**不得把重载当恢复手段自行循环尝试。**

## 6. 可选只读 app-server 握手（无 thread/turn）

仅当 §1–§5 通过、无在途回合且 D/用户允许进一步诊断时：

```powershell
& $exe app-server --help
```

预期退出码 0、打印子命令帮助。若宿主已有同一 app-server 协议的只读探针，可按适配器实际协议发送 `initialize`（`clientInfo` 名称使用 `Codex Desktop`）和 `model/list` 后立即结束子进程；记录 `initialize` 返回的版本/平台/userAgent 等实际字段（按实际结构）以及模型列表中的 `gpt-6.1-sol` 与 `reasoningEfforts` 是否含 `high`。这些列表只作**配置/能力线索**，不证明实际生效档位或模型可用性。**不要**发送 `thread/start`、`thread/resume`、`turn/start`、任何 prompt 或文件写入；没有把握构造协议时只做 `--help`，不要猜字段或启动 Desktop。

## 7. 结果判读与失败分类

| 观察 | 分类 | 动作 |
|---|---|---|
| `codex-desktop.available=true`、命令文件存在、`--version` 0、helper 存在、插件启用、可选只读握手正常（模型/档位列表是否含目标仅作线索，不单独作为失败条件） | **SMOKE-PASS** | 具备进入正式 HELLO 的本地前提；HELLO 后仍须核完整信封与 `reply.meta.sessionId` 非空且等于 `thread.remoteSessionId` |
| `spawn EINVAL` / command not found / 非 0 退出 / helper 缺失 / Code Mode unavailable | **配置/环境（启动）** | 保留原始错误、`harness`、command/version、时间；停报，不自动改用 headless `codex`，不切本地，不重发 |
| 代理超时、transport timeout、network/transport error | **配置/环境（传输）** | 停报；只按原请求/线程规则续读，不重发、不新建线程、不当额度 |
| `available=false`、命令不可执行、关键字段缺失或相互矛盾 | **配置/未知** | 记未知并停报；不静默换模型/换 harness、不切本地 |
| `models`/`reasoningEfforts` 列表缺目标模型或 `high` | **配置线索/未知** | 只记线索/未知，不单独判不可用或停报，不用静态列表作唯一准入依据；以受控正式回合结果、明确拒绝等实际证据再分类 |
| 错误原文明确“额度/配额/余额已耗尽” | **额度耗尽** | 仅此类按 `references/protocol.md` §0.3 处理；其余一律不归额度 |
| rollout 文件出现/有 READY 字样，但 peer 工具没有回信或 `remoteSessionId` 空 | **非验收证据** | 不作为 READY/回信；按失败/会话身份规则停报留证 |
| 任何不确定 | **未知** | 停报，不尝试第二个 harness，不重建线程 |

## 8. 烟测记录最小字段

`时间 | 操作者 | 操作范围(本地只读预检/未实发) | peer_status 关键字段 | codex-desktop command/version | 同目录/其它 codex.exe --version | helper 路径/大小 | 代理变量(脱敏) | 插件状态/是否重载 | 可选握手结果 | 结论(SMOKE-PASS/FAIL/UNKNOWN) | 失败原文与分类 | 未做项`。该记录只留诊断值，不贴完整环境或凭据。
