<#
.SYNOPSIS
    Executor/Supervisor 讨论文档的机械门（协议 §8）。

.DESCRIPTION
    检查两类东西，全部是机械可判定的，不做任何"内容对不对"的判断：

    【结构门】
      V1 四元组不完整   条目首块缺 异议/依据/改动 之一；引用回帖缺四项之一
      V2 结论非法       引用回帖的 **结论** 为空或不在枚举内（字段缺失由 V1 报）
      V3 有异议未回应   看条目【最新一块】：给了「成立」即关闭（谁写都算）；否则球在最后说话者的对方，
                        讨论已推进到后续轮仍无「成立」即报
      V4 改动无归属      **改动** 既不是"未改动"也不是 `跑了 … → …`，也不含 `文件:行号`（空值同样算）
      V6 未改动但无理由  **改动** 写了"未改动"却没给理由
      V10 未改动但无阻塞 **仅 -StrictWork**：写了"未改动"、给了理由，却没写 `阻塞：<用户裁决|集群资源|外部依赖>`。
          不报的三种：结论=不成立；撤回自己的异议（末块作者=开条目者）；没开开关。
                         结论是"不成立"时不报——本来就没东西要改。
      V7 子编号写法     写了 `(R1-3)` 这类子编号，本协议只认 `(R<n>)`
      V8 回帖不在条目内  回帖没落在任何条目的区间内（典型：写到 `## (Rn)` 之后）
      V9 回帖标签非法    长得像回帖、却不是两种合法写法（如 `[Supervisor->Executor]`）
      V11 自问自答      **仅 -StrictWork**：同一角色在一条目内连写两块（首块按 `### S/E` 前缀计）。
                        因为「成立」谁写都能关闭条目，"自己提、自己关"必须挡住

    【哈希门】
      V5 正文已变       正文区（模式 A）或交付物（模式 B）的 SHA-256 与记录不符

    哈希记录存在 `<讨论文档>.bodyhash` 里。首次运行用 -UpdateHash 建立基线，
    之后每轮默认只比对。
    -UpdateHash 有两道自保护：有结构违规时拒绝重置；旧基线与当前不一致又没给 -ConfirmRegistered 时
    也拒绝，并追加一条「V5 基线未重置」使退出码非零——否则它就成了洗掉 V5 的后门。

.PARAMETER Doc
    讨论文档路径。

.PARAMETER Deliverable
    模式 B 下要监视的交付物（如 main.tex）。模式 A 不需要传，正文区在讨论文档内。

.PARAMETER UpdateHash
    用当前哈希覆盖基线。**只有在确认本轮改动都已正确登记后才用**。
    有结构违规时会拒绝写入；旧基线与当前不一致时还要同时给 `-ConfirmRegistered`。

.PARAMETER ConfirmRegistered
    与 `-UpdateHash` 连用，表示"本轮正文改动已在讨论区登记过"（如 `(F<n>)` 誊写块）。
    不给这个开关时，基线不一致会被拒绝重置——防止 `-UpdateHash` 变成洗掉 V5 的后门。

.PARAMETER StrictWork
    启用 V10（未改动但无阻塞归类）。

    本开关只对新文档有意义：2026-12 之前的讨论文档里，"未改动，理由：需先做 X" 是合法的，
    不传开关时保持原判定，历史文档照旧通过。**Assistant 新建讨论文档时必须传。**

    为什么单独一条门：旧规则下"未改动"零成本且完全合规，于是复核方把该自己动手的事
    写成"需……后才能判断"退回给对方，一轮下来一条没改也过门。V10 要求任何"未改动"
    都落到三类阻塞之一（用户裁决 / 集群资源 / 外部依赖），并写明本地做不到的是哪一步。

.EXAMPLE
    # 脚本在 skill 根目录下，不在项目工作目录下。用绝对路径调用：
    $skill = "$env:USERPROFILE\.agents\skills\executor-supervisor-debate"

    # 建立基线（新建文档必须带 -StrictWork）
    & "$skill\scripts\check_contract.ps1" -Doc report.md -UpdateHash -StrictWork

    # 每轮收尾时检查
    & "$skill\scripts\check_contract.ps1" -Doc report.md -StrictWork

    # 旧文档（2026-12 之前建立的）：不传 -StrictWork，保持原判定
    & "$skill\scripts\check_contract.ps1" -Doc legacy.md

    # 模式 B
    & "$skill\scripts\check_contract.ps1" -Doc main.review.md -Deliverable main.tex -StrictWork

.NOTES
    只读，不修改讨论文档；仅在 -UpdateHash 时写 .bodyhash 文件。
    退出码：0 = 无违规，1 = 有违规。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Doc,
    [string]$Deliverable,
    [switch]$UpdateHash,
    [switch]$ConfirmRegistered,
    [switch]$StrictWork
)

$ErrorActionPreference = 'Stop'

# 字段解析与 derive_pending.ps1 共用一份实现（见 _fields.ps1）。
# 两个脚本各写一套是"门通过但视图不关"的根源，不要再复制粘贴回去。
. (Join-Path $PSScriptRoot '_fields.ps1')

if (-not (Test-Path -LiteralPath $Doc)) { throw "找不到讨论文档：$Doc" }

$lines = Get-Content -LiteralPath $Doc -Encoding utf8
$violations = New-Object System.Collections.ArrayList

# ---------- 1. 切出正文区，算哈希 ----------
# 正文区边界优先用栅栏；没有栅栏就退回到"第一个 R 块之前"。
# §2 已规定 R1 标题本身就是讨论区起点，所以两种切法等价。
$FENCE = '<!-- ═══ 正文结束 ═══ -->'
$bodyEnd = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i].Trim() -eq $FENCE) { $bodyEnd = $i; break }
}
if ($bodyEnd -lt 0) {
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^##\s*\(R\d+\)\[') { $bodyEnd = $i; break }
    }
}

if ($Deliverable) {
    # 模式 B：交付物在外部
    if (-not (Test-Path -LiteralPath $Deliverable)) { throw "找不到交付物：$Deliverable" }
    $bodyText = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $Deliverable).Path, [System.Text.Encoding]::UTF8)
    $hashTarget = $Deliverable
}
elseif ($bodyEnd -ge 0) {
    # 模式 A：正文区在边界之前。bodyEnd = 0 表示第一个 R 块就在首行，正文为空——
    # 这是合法情形（空正文的讨论文档），不能当成"找不到边界"而报 V5。
    $bodyText = if ($bodyEnd -eq 0) { '' } else { ($lines[0..($bodyEnd - 1)] -join "`n") }
    $hashTarget = "正文区（前 $bodyEnd 行）"
}
else {
    $bodyText = $null
    $hashTarget = $null
    [void]$violations.Add('V5 无法计算哈希：找不到 `正文结束` 栅栏，也找不到第一个 R 块，且没传 -Deliverable')
}

$currentHash = $null
if ($null -ne $bodyText) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($bodyText)
    $currentHash = ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
    $sha.Dispose()
}

# ---------- 2. 解析条目与回帖 ----------
$itemRx  = '^###\s+([SE]\d+\.\d+)\b'
# 回帖标签两种写法都认：`> (R2)[Executor->Supervisor] E2.1`
# 以及带括号说明的写法：`> (R2)[Executor->Supervisor]（E2.1，回应 S1.1）`
$replyRx = '^>\s*\((R\d+)\)\[(Supervisor|Executor->Supervisor)\]\s*[（(]?\s*([SE]\d+\.\d+)'

$items = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match $itemRx) {
        $items += [pscustomobject]@{ Id = $matches[1]; Line = $i; End = $lines.Count; Replies = @() }
    }
}

# 条目区间 = [`### 条目` 那一行, 下一个一/二/三级标题)。
# 下一个 `## (Rn)` 轮次标题也算边界——这就是"原地回帖"的机械定义，V8 用它判错放。
foreach ($it in $items) {
    for ($j = $it.Line + 1; $j -lt $lines.Count; $j++) {
        if ($lines[$j] -match '^#{1,3}\s+') { $it.End = $j; break }
    }
}

$maxRound = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
    # 轮次推进既看 `## (Rn)[角色]` 标题（开新条目的那一轮），也看 `> (Rn)[角色]` 回帖。
    # 只数回帖会漏掉"某轮只开条目、没写回帖"的情形，也会让只有 R1 的新文档算成 R0。
    if ($lines[$i] -match '^#{1,2}\s*\((R\d+)\)\[') {
        $hr = [int]($matches[1] -replace 'R', '')
        if ($hr -gt $maxRound) { $maxRound = $hr }
    }
    if ($lines[$i] -match $replyRx) {
        $rr = [int]($matches[1] -replace 'R', '')
        if ($rr -gt $maxRound) { $maxRound = $rr }
        $author = if ($matches[2] -eq 'Executor->Supervisor') { 'Executor' } else { 'Supervisor' }
        $label = $matches[3]

        # 归属看【位置】，不看标签。协议 §2 规定回帖标签只留本块编号（如 E2.1），
        # 不写 →S1.1——"原地回帖已经隐含了指向"。所以标签根本不是目标条目编号，
        # 拿它去匹配 `### 条目` 会把每个正常回帖都判成对象不明。
        $owner = $null
        foreach ($it in $items) {
            if ($i -gt $it.Line -and $i -lt $it.End) { $owner = $it; break }
        }

        if (-not $owner) {
            # V8 回帖不在任何条目内：典型错法是写到 `## (Rn)` 轮次标题之后。
            # 这种回帖前面最近的标题是轮次标题而不是条目标题，谁也说不清它回的是哪一条。
            # 不把它挂到任何条目上——否则 V3 会错怪上一条目，真正的问题反而被盖住。
            [void]$violations.Add("V8 回帖不在任何条目内：第 $($i + 1) 行的 $label 没有落在任何条目的区间里（常见原因是写到了 ``## (Rn)`` 轮次标题之后）；回帖必须原地紧跟自己的条目")
        }
        else {
            $owner.Replies += [pscustomobject]@{
                Round  = $rr
                Author = $author
                Label  = $label
                Line   = $i
            }
        }
    }
}

# 块的边界：任意标题行、任意回帖行。块从边界行开始，到下一个边界行之前结束。
$bounds = New-Object System.Collections.Generic.List[int]
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^#{1,3}\s+' -or $lines[$i] -match $replyRx) { $bounds.Add($i) }
}
$bounds = @($bounds | Sort-Object -Unique)

function Get-BlockEnd {
    param([int]$From)
    foreach ($b in $bounds) { if ($b -gt $From) { return $b } }
    return $lines.Count
}

# ---------- 3. 结构门 ----------
foreach ($it in $items) {
    $chunks = @()

    # 首块：条目标题 → 下一个边界。永远存在（block 至少含 `### 条目` 这一行）。
    # 首块必须单独成块检查：旧实现只在"整个条目零回帖"时才检查首块，
    # 于是条目一旦有了回帖，首块缺字段就再也查不到。
    $firstEnd = Get-BlockEnd $it.Line
    if ($firstEnd -gt $it.Line) {
        $chunks += [pscustomobject]@{
            Author = 'First'
            Label  = $it.Id
            Text   = @($lines[$it.Line..($firstEnd - 1)])
            Concl  = $null
        }
    }

    # 回帖块：收落在本条目区间内的回帖（归属已按位置算好）。
    # 区间外的回帖由 V8 单独报，不挂到任何条目上——否则 V3 会错怪上一条目。
    foreach ($rp in ($it.Replies | Sort-Object Line)) {
        $e = Get-BlockEnd $rp.Line
        $chunks += [pscustomobject]@{
            Author = $rp.Author
            Label  = $rp.Label
            Text   = @($lines[$rp.Line..($e - 1)])
            Concl  = $null
        }
    }

    $opener = if ($it.Id -like 'S*') { 'Supervisor' } else { 'Executor' }

    # V11 自问自答（仅 -StrictWork）：同一角色连写两块。
    # 只在严格模式下查，因为它是随"Supervisor 也能关闭条目"这条规则一起出现的：
    # 关闭判据是「最新一块给出 成立」，若允许同一角色接着自己回帖，
    # 提异议的人就能自己写一句 成立 把条目关掉，绕开对方——比原来的往返更糟。
    # 撤回异议有正规路径：S1.1 -> E2.1（不成立）-> S3.1（成立），仍是交替。
    if ($StrictWork) {
        $prevRole = $null
        for ($ci = 0; $ci -lt $chunks.Count; $ci++) {
            $role = if ($chunks[$ci].Author -eq 'First') { $opener } else { $chunks[$ci].Author }
            if ($null -ne $prevRole -and $role -eq $prevRole) {
                $v11msg = 'V11 自问自答：{0} 的 {1} 与上一块同属 {2}。条目内必须严格交替。' +
                    '若上一块是你本轮刚写的，删掉它（协议 §1.3 例外二），不要追加第二块'
                [void]$violations.Add(($v11msg -f $it.Id, $chunks[$ci].Label, $role))
            }
            $prevRole = $role
        }
    }

    foreach ($c in $chunks) {
        $need = @('异议', '依据', '改动')
        # 结论只属于引用回帖。首块（无论 S 开条目还是 E 自己新开条目）不是回帖，不要求结论。
        if ($c.Author -ne 'First') { $need += '结论' }
        $missing = @()
        foreach ($n in $need) { if (-not (Test-FieldPresent -Lines $c.Text -Name $n)) { $missing += "**$n**" } }
        if ($missing.Count -gt 0) {
            [void]$violations.Add(("V1 四元组不完整：{0}（{1} 的块，缺 {2}）" -f $c.Label, $c.Author, ($missing -join ' ')))
        }

        # 结论取值：与 derive_pending.ps1 共用 Get-FieldValue，两个脚本取到的必然是同一个值。
        # 支持字段拆行（`**结论**` 下一行写 `成立`），也不再要求结论落在块尾。
        $concl = Get-FieldValue -Lines $c.Text -Name '结论' -Last
        $c.Concl = $concl

        # V2 结论取值合法性：对所有引用回帖生效（Supervisor 回帖也要给结论）
        if ($c.Author -ne 'First' -and $null -ne $concl) {
            if ($concl -eq '') {
                [void]$violations.Add("V2 结论为空：$($c.Label) 有「结论」字段但没有取值")
            }
            elseif ($concl -notin @('成立', '部分成立', '不成立', '未决')) {
                [void]$violations.Add("V2 结论取值非法：$($c.Label) 写的是「$concl」，只能是 成立/部分成立/不成立/未决")
            }
        }

        # V4 改动无归属 / V6 未改动但无理由 / V10 未改动但无阻塞归类。
        # 同样按字段行解析，拆行写法也能正确取到值。
        # 字段在、但取值为空，也算"没有归属"——否则空「改动」能一路过 V1。
        $change = Get-FieldValue -Lines $c.Text -Name '改动' -Last
        if ($null -ne $change) {
            if ($change -eq '') {
                [void]$violations.Add(('V4 改动无归属：{0} 的「改动」字段是空的，既没写 `文件:行号`，也没写"未改动，理由：…"' -f $c.Label))
            }
            elseif ($change -match '^未改动') {
                if ($change -notmatch '理由') {
                    [void]$violations.Add(('V6 未改动但无理由：{0} 的「改动」写了未改动，却没给理由' -f $c.Label))
                }
                # V10 只在 -StrictWork 下生效（旧文档不传开关，保持原判定）。
                # 结论 = 不成立时不报：本来就没东西要改，未改动是正确动作。
                # 结论缺失/为空时也不在这里报（V1/V2 已经报过了，不重复罚）。
                # 撤回自己的异议时不报：S1.1 -> E2.1（不成立）-> S3.1（成立）里，
                # 末块作者就是开条目的人，它写"成立"是承认对方对，本来就没有东西要改。
                # 判据：不是首块（首块是开条目，不是撤回）且作者 == 开条目的人。
                elseif ($StrictWork -and $null -ne $concl -and $concl -ne '' -and $concl -ne '不成立' -and
                        -not (($c.Author -ne 'First') -and ($c.Author -eq $opener))) {
                    if ($change -notmatch '阻塞\s*[：:]\s*(用户裁决|集群资源|外部依赖)') {
                        $v10msg = 'V10 未改动但无阻塞归类：{0} 的「改动」写了未改动（理由：…），但没写 `阻塞：<用户裁决|集群资源|外部依赖>`。能改就改、能跑就跑；确实做不到时，写明本地做不到的是哪一步、卡在哪一类。'
                        [void]$violations.Add(($v10msg -f $c.Label))
                    }
                }
            }
            elseif ($change -match '^跑了') {
                # 第二种合法写法：`跑了 <命令> → <产物路径>`。
                # 只查有没有箭头与箭头后有东西——命令对不对是内容判断，机械门不管。
                if ($change -notmatch '(→|->)\s*\S') {
                    [void]$violations.Add(('V4 改动无归属：{0} 的「改动」写了"跑了"，但没有 `→ <产物路径>`，看不出跑出了什么' -f $c.Label))
                }
            }
            elseif ($change -notmatch '[^\s`]+:\d+') {
                [void]$violations.Add(('V4 改动无归属：{0} 的「改动」既不是"未改动"，也不是"跑了 … → …"，也没有 `文件:行号`' -f $c.Label))
            }
        }
    }

    # V3 有异议但未回应：球权规则与 derive_pending.ps1 相同——看【最新一块】的归属与结论，
    # 而不是"历史上有没有对方回帖"。后者会被 S1.1 -> E2 -> S3 这种追加绕过：
    # 旧的 E2 让 V3 通过，但最新那块 S3 其实没人回应。
    # 区间定义两个脚本一致：[### 条目, 下一个一/二/三级标题)，归属都按位置。
    # 落在区间外的回帖由 V8 报，两边都不认它，所以不会再出现"门过了、视图却不关"。
    #   最新块给出 结论 = 成立（无论 S 还是 E）  -> 已关闭
    #   否则                                    -> 球在最后说话者的对方
    $itemRound = [int](($it.Id -split '\.')[0] -replace '[SE]', '')
    $lastAuthor = if ($chunks.Count -gt 0) { $chunks[-1].Author } else { 'First' }
    if ($lastAuthor -eq 'First') { $lastAuthor = $opener }
    $lastConcl = if ($chunks.Count -gt 0) { $chunks[-1].Concl } else { $null }
    if ($lastConcl -eq '成立') { $ballWith = '——' }
    elseif ($lastAuthor -eq 'Executor') { $ballWith = 'Supervisor' }
    else { $ballWith = 'Executor' }
    if ($ballWith -ne '——' -and $maxRound -gt $itemRound) {
        [void]$violations.Add("V3 有异议但未回应：$($it.Id) 由 $opener 提出于 R$itemRound，讨论已到 R$maxRound，最新一块未给出「成立」结论，球在 $ballWith")
    }
}

# ---------- 4. 子编号写法检查（V7） ----------
# `(R1-3)` 这类子编号不被解析，会被当成"没有回帖"进而误报 V3，所以单独检查。
# 不限行首：标题、正文、引用里出现都不该有——只要写成 `(Rn-m)` 就是错的。
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '\(R\d+\s*[-–—]\s*\d+\)') {
        [void]$violations.Add("V7 子编号写法不被解析：第 $($i + 1) 行写了 ``(R<n>-<m>)``，应改成 ``(R<n>)``")
    }
}

# ---------- 4b. 非法回帖标签（V9） ----------
# 看起来像回帖、却不符合 §2 两种合法写法的行：`[Supervisor->Executor]`、全角括号、
# 漏了行首 `>`、`[Executor]` 以外的第三种角色名等等。
# 这些行不会被当成回帖，会被并进上一块——错误被吞掉只是小事，真正的危险是
# 它们自己的 `**结论**` 会被 Get-FieldValue -Last 当成上一块的值，凭空伪造一个结论。
$looseReplyRx = '^\s*>?\s*[（(]\s*R\d+\s*[）)]\s*[\[［]'
# 两种合法的非回帖控制记录，必须排除，否则 V9 会反过来咬它们：
#   `[Executor] 接受，无异议` —— 早停确认
#   `[Assistant] 位置纠错`    —— 协议 §1 的 V8 纠错留痕
$ctrlRx = '^>\s*\(R\d+\)\[Executor\]\s*接受'
$posFixRx = '^>\s*\(R\d+\)\[Assistant\]\s*位置纠错'
$v9msg = 'V9 回帖标签非法：第 {0} 行「{1}」不符合合法回帖写法；只认 `> (R<n>)[Supervisor]` 与 `> (R<n>)[Executor->Supervisor]`（半角括号、行首 `>`）'
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match $looseReplyRx -and $lines[$i] -notmatch $replyRx `
            -and $lines[$i] -notmatch $ctrlRx -and $lines[$i] -notmatch $posFixRx) {
        [void]$violations.Add(($v9msg -f ($i + 1), $lines[$i].Trim()))
    }
}

# ---------- 5. 哈希门 ----------
$hashFile = "$Doc.bodyhash"
$hashMsg = ''
if ($null -ne $currentHash) {
    if ($UpdateHash) {
        # 自保护一：有结构违规时拒绝重置基线。
        if ($violations.Count -gt 0) {
            $hashMsg = "拒绝更新基线：当前还有 $($violations.Count) 条违规，先修完再重置"
        }
        # 自保护二：旧基线与当前不一致时，必须显式确认"改动已登记"才能覆盖。
        # 否则 `-UpdateHash` 就是一条洗掉 V5 的后门——正文偷偷改了，一加这个参数基线就跟着变。
        elseif (Test-Path -LiteralPath $hashFile) {
            $prev = (Get-Content -LiteralPath $hashFile -Raw -Encoding ascii).Trim()
            if ($prev -ne $currentHash -and -not $ConfirmRegistered) {
                $hashMsg = ("拒绝更新基线：旧基线 {0}… 与当前 {1}… 不一致。" +
                    "先确认本轮正文改动已在讨论区登记（如 (F<n>) 誊写块），" +
                    "再同时加 -UpdateHash -ConfirmRegistered 重置") -f `
                    $prev.Substring(0, [Math]::Min(16, $prev.Length)), $currentHash.Substring(0, 16)
                # 拒绝必须让退出码非零，否则自动调用者会把"没重置"当成功。
                # 不借用普通 V5 的措辞：这不是"正文已变"，是"正文变了却不肯确认登记"。
                [void]$violations.Add('V5 基线未重置：旧基线与当前正文不一致，且没给 -ConfirmRegistered；本轮正文改动先登记（如 (F<n>) 誊写块）再重置')
            }
            else {
                Set-Content -LiteralPath $hashFile -Value $currentHash -Encoding ascii -NoNewline
                $hashMsg = "已更新基线：$currentHash"
            }
        }
        else {
            Set-Content -LiteralPath $hashFile -Value $currentHash -Encoding ascii -NoNewline
            $hashMsg = "已建立基线：$currentHash"
        }
    }
    elseif (Test-Path -LiteralPath $hashFile) {
        $prev = (Get-Content -LiteralPath $hashFile -Raw -Encoding ascii).Trim()
        if ($prev -ne $currentHash) {
            [void]$violations.Add("V5 正文已变：基线 $($prev.Substring(0,[Math]::Min(16,$prev.Length)))… 当前 $($currentHash.Substring(0,16))…")
            $hashMsg = "哈希不符（$hashTarget）"
        }
        else { $hashMsg = "哈希一致（$hashTarget）" }
    }
    else {
        $hashMsg = "无基线（首次请加 -UpdateHash）；当前 $currentHash"
    }
}

# ---------- 6. 输出 ----------
"讨论文档: $Doc"
"条目数: $($items.Count)   最大轮次: R$maxRound"
if ($hashMsg) { "哈希: $hashMsg" }
""
if ($violations.Count -eq 0) {
    "机械门通过：无违规。"
    exit 0
}
else {
    "机械门未通过，$($violations.Count) 条违规："
    foreach ($v in $violations) { "  - $v" }
    exit 1
}