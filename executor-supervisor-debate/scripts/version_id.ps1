<#
.SYNOPSIS
    D ↔ Codex 跨端通道的受控文件集版本身份（VERSION-ID）计算器。

.DESCRIPTION
    本脚本只读文件、只输出文本，不修改任何工作文件。它服务于
    references/codex-channel.md §4 的版本身份核对：把一次请求明确列出的
    受控文件按原始字节算出 SHA-256，再按规范化相对路径的序数顺序拼成
    复合串并哈希，得到唯一的 VERSION-ID。

    算法（必须与手册逐字一致，改动任何一步都会使两端算出的身份不同）：
      1. 每个文件按原始字节计算 SHA-256（小写十六进制）与字节数。
      2. 路径必须是相对 -Root 的路径；统一用 '/'，去掉开头 './'；
         拒绝绝对路径、'..'、'.' 段、空路径、重复路径（忽略大小写比较）。
      3. 按规范化路径的 [string]::CompareOrdinal 升序排序（区分大小写）。
      4. 每个文件拼一行：<相对路径> + TAB + <sha256> + TAB + <字节数> + LF；
         复合串编码为 UTF-8（无 BOM），行与行直接相连，末尾保留 LF。
      5. 对复合串的 UTF-8 字节再算 SHA-256，即 VERSION-ID。

    输出固定为两段，便于直接粘进请求/回信信封：
        VERSION-ID: <64位小写十六进制>
        FILES:
        - <相对路径> = <64位小写十六进制>
    每个受控文件一行，顺序与公式中的序数排序一致。信封的 INPUT-FILES /
    OUTPUT-FILES 原样使用 FILES: 下的各行。

.PARAMETER Root
    共享工作目录（绝对路径或当前目录可解析的相对路径）。所有受控文件
    必须位于该目录之下；本脚本不跟随目录通配符，只接受明确文件路径。

.PARAMETER Path
    受控文件相对 -Root 的路径，可传一个或多个（PowerShell 中用逗号分隔）。
    必须逐个文件显式列出；不支持通配符、目录或全仓库自动扫描。

.EXAMPLE
    pwsh -NoProfile -File scripts/version_id.ps1 -Root 'G:\work' -Path 'report.md'
    # 或在本机 PowerShell 5.1 兼容环境：
    & '.\scripts\version_id.ps1' -Root 'G:\work' -Path 'report.md','data\run1.csv'

.NOTES
    本脚本为跨端新增辅助脚本；不改变 check_contract.ps1 / derive_pending.ps1
    的既有合约与输出。PowerShell 5.1 兼容；文件以 UTF-8 BOM 保存以正确解析
    中文注释。错误走 stderr 且退出码 1；成功退出码 0。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Root,

    [Parameter(Mandatory = $true)]
    [string[]]$Path
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

<#
.SYNOPSIS
    计算一段字节的 SHA-256 小写十六进制串。
.DESCRIPTION
    只负责哈希，不读写文件；显式释放算法对象，避免 Windows PowerShell 中
    长时间运行时的资源残留。
#>
function Get-Sha256Hex {
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)

    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hashBytes = $sha.ComputeHash($Bytes)
        return ([System.BitConverter]::ToString($hashBytes) -replace '-', '').ToLowerInvariant()
    }
    finally {
        $sha.Dispose()
    }
}

<#
.SYNOPSIS
    把调用方给的文件路径规范化为相对工作目录的 '/' 形式。
.DESCRIPTION
    只做纯字符串规范化与安全校验，不访问文件系统：
      - 反斜杠转正斜杠；
      - 循环去掉开头的 './'；
      - 拒绝空串、绝对路径（盘符或前导 '/'）、含 '.' 或 '..' 段、含通配符；
      - 不改变大小写，不折叠尾随点或空格（交给文件系统精确解析）。
    规范化失败时抛出带原因的消息，由主流程转成非零退出。
#>
function ConvertTo-NormalizedRelativePath {
    param([Parameter(Mandatory = $true)][string]$RawPath)

    if ([string]::IsNullOrWhiteSpace($RawPath)) {
        throw '路径为空。'
    }
    $p = $RawPath.Trim()
    $p = $p -replace '\\', '/'
    # 绝对路径（Windows 盘符或 UNC/根路径）一律拒绝：恒等身份必须可跨端复现。
    if ($p -match '^[A-Za-z]:' -or $p.StartsWith('/')) {
        throw "只接受相对 -Root 的路径，拒绝绝对路径：$RawPath"
    }
    while ($p.StartsWith('./')) {
        $p = $p.Substring(2)
    }
    if ($p.Length -eq 0) {
        throw '规范化后路径为空。'
    }
    # 通配符会悄悄把受控集扩大成目录扫描，与“逐个显式列出”的合约冲突。
    if ($p.IndexOfAny([char[]]'*?[]') -ge 0) {
        throw "受控文件必须显式列出，拒绝通配符：$RawPath"
    }
    $segments = $p.Split('/')
    foreach ($seg in $segments) {
        if ($seg.Length -eq 0 -or $seg -eq '.' -or $seg -eq '..') {
            throw "路径含空段、'.' 或 '..'，不安全或不可复现：$RawPath"
        }
    }
    return ($segments -join '/')
}

try {
    if (-not (Test-Path -LiteralPath $Root -PathType Container)) {
        throw "工作目录不存在或不是目录：$Root"
    }
    # 解析为绝对路径，后续用“根 + 分隔符”前缀校验文件确实在根之下。
    $rootFull = (Resolve-Path -LiteralPath $Root).ProviderPath.TrimEnd('\', '/')

    # PowerShell 参数传数组时可能带 null 元素；统一过滤并保证非空清单。
    $rawPaths = @($Path | Where-Object { $null -ne $_ })
    if ($rawPaths.Count -eq 0) {
        throw '至少需要一个受控文件路径。'
    }

    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    $entries = New-Object 'System.Collections.Generic.List[object]'

    foreach ($raw in $rawPaths) {
        $rel = ConvertTo-NormalizedRelativePath -RawPath ([string]$raw)
        # 忽略大小写去重：Windows 上 report.md 与 REPORT.md 是同一文件，
        # 若都计入会使复合串依赖调用方写法，破坏身份唯一性。
        if (-not $seen.Add($rel)) {
            throw "受控文件清单存在重复路径（忽略大小写）：$rel"
        }
        $full = Join-Path -Path $rootFull -ChildPath ($rel -replace '/', '\')
        if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
            throw "受控文件不存在或不是普通文件：$rel"
        }
        $resolved = (Resolve-Path -LiteralPath $full).ProviderPath
        # 防越界：解析后的真实路径必须仍以工作目录为前缀（比如符号链接逃逸）。
        $prefix = $rootFull.TrimEnd('\') + '\'
        if (-not $resolved.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "受控文件解析后越出工作目录：$rel"
        }
        $bytes = [System.IO.File]::ReadAllBytes($resolved)
        $sha = Get-Sha256Hex -Bytes $bytes
        $entries.Add([pscustomobject]@{
            Rel   = $rel
            Sha   = $sha
            Bytes = [long]$bytes.Length
        })
    }

    # 插入排序 + CompareOrdinal：文件数很少，且需明确区分大小写、不随区域设置变化。
    # 不能用 Sort-Object 的区域性默认排序，否则不同机器可能产生不同 VERSION-ID。
    $sorted = New-Object 'System.Collections.Generic.List[object]'
    foreach ($item in $entries) {
        $insertAt = $sorted.Count
        for ($i = 0; $i -lt $sorted.Count; $i++) {
            if ([string]::CompareOrdinal($item.Rel, $sorted[$i].Rel) -lt 0) {
                $insertAt = $i
                break
            }
        }
        $sorted.Insert($insertAt, $item)
    }

    # 构造复合串。这里刻意显式写 "`n"（LF）而不是 Environment.NewLine，
    # 否则同一份文件在 Windows/Linux 两端会得到不同 VERSION-ID。
    $sb = New-Object System.Text.StringBuilder
    foreach ($item in $sorted) {
        [void]$sb.Append($item.Rel)
        [void]$sb.Append("`t")
        [void]$sb.Append($item.Sha)
        [void]$sb.Append("`t")
        [void]$sb.Append($item.Bytes.ToString([System.Globalization.CultureInfo]::InvariantCulture))
        [void]$sb.Append("`n")
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $compositeBytes = $utf8NoBom.GetBytes($sb.ToString())
    $versionId = Get-Sha256Hex -Bytes $compositeBytes

    # 输出合约：固定两段，FILES 下每行一个受控文件，顺序即序数排序结果。
    Write-Output ("VERSION-ID: " + $versionId)
    Write-Output "FILES:"
    foreach ($item in $sorted) {
        Write-Output ("- " + $item.Rel + " = " + $item.Sha)
    }
    exit 0
}
catch {
    [Console]::Error.WriteLine("version_id.ps1 错误：" + $_.Exception.Message)
    exit 1
}
