<#
.SYNOPSIS
    四元组字段解析 —— check_contract.ps1 与 derive_pending.ps1 共用。

.DESCRIPTION
    这个文件存在的唯一理由：两个脚本以前各写一套字段解析，规则不同——
    一个取第一处 `**结论**`、一个取最后一处；一个支持字段拆行、一个不支持；
    一个认字段行、一个在整块里做子串匹配。结果是同一条回帖在机械门里算"已回应"，
    在待办视图里却永远"待回应"。解析规则只在这里定义一次，两边 dot-source 它。

    字段行的定义：去掉最多一层 `>` 引用前缀、再去掉可选列表符号（`-` `*` `+`）之后，
    以 `**字段名**` 开头的行。取值可以写在冒号后面，也可以写在下一行。

    为什么只允许一层 `>`：嵌套引文（`> > **结论**：…`）是别人原文的转述，
    不属于本块的字段。允许无限层就等于允许用引文伪造四元组。

.NOTES
    纯函数，无副作用，不读写文件。
#>

function Get-FieldValue {
    <#
    .SYNOPSIS
        取某个字段的取值。字段不存在返回 $null；字段存在但没写值返回空串。
    .PARAMETER Lines
        待解析的行数组（一个回帖块，或一个条目的首块）。
    .PARAMETER Name
        字段名，不带星号，例如 `结论`。
    .PARAMETER Last
        同一块里出现多次时取最后一个。结论取值应当用 -Last，
        因为回帖自己的字段总在转述文字之后。
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][AllowEmptyString()][string[]]$Lines,
        [Parameter(Mandatory = $true)][string]$Name,
        [switch]$Last
    )

    $pattern = '^\s*>?\s*[-*+]?\s*\*\*' + [regex]::Escape($Name) + '\*\*\s*[：:]?\s*(.*)$'
    $values = @()

    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match $pattern) {
            $value = $matches[1].Trim()
            if ($value -eq '') {
                # 字段名后换行写值：向下找第一个非空行，剥掉引用前缀与列表符号。
                # 三种情况都停，不取值：
                #   ① 撞到下一个字段行 —— 本字段确实没写值，不能把别人的取值抢过来；
                #   ② 剥一层后仍以 `>` 开头 —— 这是嵌套引文，转述的是别人的话；
                #   ③ 空行 —— 跳过，继续往下找。
                # ② 是必须的：否则 `**改动**` 下一行写成 `> > **依据**：file:1` 时，
                # 剥一层得到 `> **依据**：file:1`，既不是字段行、又含 `file:1`，
                # 会被当成「改动」的取值，V4 就误判成"有归属"。
                for ($j = $i + 1; $j -lt $Lines.Count; $j++) {
                    $next = ($Lines[$j] -replace '^\s*>?\s*[-*+]?\s*', '').Trim()
                    if ($next -eq '') { continue }
                    if ($next -match '^>') { break }
                    if ($next -match '^\*\*[^*]+\*\*') { break }
                    $value = $next
                    break
                }
            }
            $values += $value
        }
    }

    if ($values.Count -eq 0) { return $null }
    if ($Last) { return $values[-1] }
    return $values[0]
}

function Test-FieldPresent {
    <#
    .SYNOPSIS
        只判断字段行在不在，不关心取值（V1 四元组完整性用）。
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][AllowEmptyString()][string[]]$Lines,
        [Parameter(Mandatory = $true)][string]$Name
    )
    $pattern = '^\s*>?\s*[-*+]?\s*\*\*' + [regex]::Escape($Name) + '\*\*'
    foreach ($ln in $Lines) {
        if ($ln -match $pattern) { return $true }
    }
    return $false
}
