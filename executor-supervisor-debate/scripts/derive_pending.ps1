<#
.SYNOPSIS
    从 Executor/Supervisor 讨论文档机械推导「待办视图」。

.DESCRIPTION
    规则（协议 §5）——看每个条目【最新一块】的类型：

        最新一块给出 结论 = 成立（无论 S 块还是 E 块）  -> 已关闭
        最新一块是 S 块（Supervisor 提的/回的）        -> 球在 Executor，待回应
        最新一块是 E 块，结论 ∈ {部分成立,不成立,未决}  -> 球在 Supervisor，待裁定
        E 块存在但缺「结论」字段                      -> 视同未决，球在 Supervisor
        最后两块同属一个角色（自问自答）              -> 不算关闭，按上表回落

    条目 = 讨论区里形如 `### S1.3` / `### E4.10` 的三级标题。
    块   = 条目下形如 `> (R2)[Executor->Supervisor] E2.3` 的引用行（或首轮无引用行的 S 块）。

.PARAMETER Doc
    讨论文档路径。

.PARAMETER Format
    Markdown（默认，直接贴进讨论区）或 Text（终端速览）。

.EXAMPLE
    $skill = "$env:USERPROFILE\.agents\skills\executor-supervisor-debate"
    & "$skill\scripts\derive_pending.ps1" -Doc "G:\proj\AgentWorkSpace\report.md"

.NOTES
    只读操作，不修改任何文件。UTF-8 无 BOM 输出。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Doc,

    [ValidateSet('Markdown', 'Text')]
    [string]$Format = 'Markdown'
)

$ErrorActionPreference = 'Stop'

# 字段解析与 check_contract.ps1 共用一份实现（见 _fields.ps1）。
# 两个脚本各写一套是"门通过但视图不关"的根源，不要再复制粘贴回去。
. (Join-Path $PSScriptRoot '_fields.ps1')

if (-not (Test-Path -LiteralPath $Doc)) {
    throw "找不到讨论文档：$Doc"
}

$lines = Get-Content -LiteralPath $Doc -Encoding utf8

# ---------- 1. 定位所有条目标题 ----------
$items = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^###\s+([SE]\d+\.\d+)\b') {
        $items += [pscustomobject]@{
            Id    = $matches[1]
            Start = $i
        }
    }
}

if ($items.Count -eq 0) {
    Write-Output '（未找到任何条目：讨论区里没有 `### S<n>.<m>` 或 `### E<n>.<m>` 标题）'
    return
}

# ---------- 2. 逐条判定 ----------
$result = @()
for ($k = 0; $k -lt $items.Count; $k++) {
    $it = $items[$k]
    $end = if ($k + 1 -lt $items.Count) { $items[$k + 1].Start } else { $lines.Count }

    # 条目区间与 check_contract.ps1 完全一致：[### 条目, 下一个一/二/三级标题)。
    # 两边用同一个定义，才不会出现"门说已回应、视图说还待办"的分歧。
    # 回帖放到 `## (Rn)` 轮次标题之后会落在区间外，两边都看不到它——
    # 这时由结构门的 V8 报错，不需要这里再造一个隐式信号。
    for ($j = $it.Start + 1; $j -lt $end; $j++) {
        if ($lines[$j] -match '^#{1,3}\s+') { $end = $j; break }
    }

    $block = $lines[$it.Start..($end - 1)]

    # 最新一块：最后一个回帖引用行；没有则视为首轮 S 块。
    # 只认 `[Supervisor]` 与 `[Executor->Supervisor]` 两种标签：
    # `> (Rn)[Executor] 接受，无异议` 是早停控制记录，不是回帖（协议 §7），
    # 认进来会把它当成 Supervisor 说话，把条目的真实最新块盖掉。
    $quotes = @($block | Where-Object { $_ -match '^>\s*\(R\d+\)\[(Supervisor|Executor->Supervisor)\]' })
    $lastQuote = if ($quotes.Count -gt 0) { $quotes[-1] } else { $null }

    # 判定"谁最后说话"
    #   - 有引用行：最后一条引用行的前缀决定（[Supervisor] 或 [Executor->Supervisor]）
    #   - 无引用行：说明这是条目的首块，作者由标题前缀决定（S* 是 Supervisor 提的，E* 是 Executor 提的）
    $lastAuthor = $null
    $conclusion = $null

    if ($null -ne $lastQuote) {
        $lastAuthor = if ($lastQuote -match '\[Executor->Supervisor\]') { 'Executor' } else { 'Supervisor' }
        # 结论只在该块范围内找：从最后一条引用行开始，到块尾。
        # 解析规则与 check_contract.ps1 共用 Get-FieldValue，两个脚本不会取到不同的值。
        $qIdx = [array]::LastIndexOf($block, $lastQuote)
        $tail = $block[$qIdx..($block.Count - 1)]
        $conclusion = Get-FieldValue -Lines $tail -Name '结论' -Last
    }
    else {
        $lastAuthor = if ($it.Id -like 'S*') { 'Supervisor' } else { 'Executor' }
    }

    # 球权 = 最后说话者的对方；唯一例外：最新一块给出「结论=成立」即视为关闭（谁写都算）。
    #
    # 但"自己提、自己关"不算关闭：条目内必须严格交替（机械门 V11 同判据）。
    # 两个脚本在这里必须一致，否则会出现"视图说已关闭、门却报 V3"的分歧。
    $roles = @()
    $roles += $(if ($it.Id -like 'S*') { 'Supervisor' } else { 'Executor' })
    foreach ($q in $quotes) {
        $roles += $(if ($q -match '\[Executor->Supervisor\]') { 'Executor' } else { 'Supervisor' })
    }
    $selfReply = ($roles.Count -ge 2 -and $roles[-1] -eq $roles[-2])

    if ($conclusion -eq '成立' -and -not $selfReply) {
        $ball = '——'
        $state = '已关闭'
    }
    elseif ($lastAuthor -eq 'Supervisor') {
        $ball = 'Executor'
        $state = if ($selfReply) { '待回应（自问自答）' } else { '待回应' }
    }
    elseif ($null -eq $conclusion) {
        # Executor 回了但没给结论 -> 回帖不完整，仍算 Supervisor 待裁（协议 §3）
        $ball = 'Supervisor'
        $state = '待裁定（缺结论）'
    }
    else {
        $ball = 'Supervisor'
        $state = "待裁定（$conclusion）"
    }

    # 事项：取首块「异议」那一行的前若干字（同样走共用解析，不自己做正则）
    $subject = Get-FieldValue -Lines $block -Name '异议'
    if ($null -eq $subject) { $subject = '' }
    if ($subject.Length -gt 60) { $subject = $subject.Substring(0, 60) + '…' }

    $result += [pscustomobject]@{
        Id         = $it.Id
        Ball       = $ball
        State      = $state
        Conclusion = if ($conclusion) { $conclusion } else { '(无)' }
        Subject    = $subject
    }
}

# ---------- 3. 输出 ----------
$open = @($result | Where-Object { $_.Ball -ne '——' })

if ($Format -eq 'Text') {
    "条目总数: $($result.Count)   待办: $($open.Count)"
    $result | Format-Table Id, Ball, State, Conclusion -AutoSize | Out-String -Width 120
    return
}

"<!-- ▼ 待办视图：派生快照，可整体替换，非历史 ▼ -->"
""
"| 编号 | 事项（一句话） | 球在 |"
"|---|---|---|"
foreach ($r in $open) {
    $s = if ($r.Subject) { $r.Subject } else { '（无异议栏）' }
    "| $($r.Id) | $s | $($r.Ball) |"
}
""
$closed = @($result | Where-Object { $_.Ball -eq '——' } | ForEach-Object { $_.Id })
if ($closed.Count -gt 0) {
    "已关闭：" + ($closed -join '、')
}
else {
    "已关闭：无"
}
""
"<!-- ▲ 待办视图结束 ▲ -->"