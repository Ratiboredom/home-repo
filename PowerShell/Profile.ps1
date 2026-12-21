#Requires -Version 7.4

# Shared profile. Run Setup.ps1 to link it to the current PowerShell host.

function global:Test-ProfileCommand {
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [string]$InstallHint
    )

    if (Get-Command $Name -ErrorAction SilentlyContinue) {
        return $true
    }

    $message = "Command '$Name' was not found on PATH."
    if ($InstallHint) {
        $message += " $InstallHint"
    }
    Write-Warning $message
    return $false
}

# -----------------------------
# Editor and shell shortcuts
# -----------------------------
# np: opens Notepad++; e: opens Windows Explorer.
Set-Alias -Name np -Value "notepad++" -Scope Global
Set-Alias -Name e -Value "explorer" -Scope Global
function global:config {
    if (Test-ProfileCommand "code" "Install VS Code and add its CLI to PATH.") {
        code $PSCommandPath
    }
}

Set-Alias -Name psconfig -Value config -Scope Global -Force

function global:Open-OmpConfig {
    if (Test-ProfileCommand "code" "Install VS Code and add its CLI to PATH.") {
        code (Join-Path $PSScriptRoot "my_custom_theme.omp.json")
    }
}
Set-Alias -Name 'ompconfig'  -Value Open-OmpConfig -Scope Global -Force
Set-Alias -Name 'omp-config' -Value Open-OmpConfig -Scope Global -Force
Set-Alias -Name 'omp-styles' -Value Open-OmpConfig -Scope Global -Force
Set-Alias -Name 'styles'     -Value Open-OmpConfig -Scope Global -Force
Set-Alias -Name 'theme'      -Value Open-OmpConfig -Scope Global -Force


function global:Reload-Profile {
    . $PSCommandPath
    Write-Host "PowerShell profile reloaded successfully!" -ForegroundColor Cyan
}
Set-Alias -Name 'reload'     -Value Reload-Profile -Scope Global -Force
Set-Alias -Name 'ps-reload'  -Value Reload-Profile -Scope Global -Force


function global:open-history {
    if ((Get-Command Get-PSReadLineOption -ErrorAction SilentlyContinue) -and
        (Test-ProfileCommand "code" "Install VS Code and add its CLI to PATH.")) {
        code (Get-PSReadLineOption).HistorySavePath
    }
}

if (Get-Module -Name PSReadLine) {
    Set-PSReadLineKeyHandler -Chord "Alt+RightArrow" -Function ForwardWord
}

# -----------------------------
# Fuzzy navigation
# -----------------------------
# fo: fuzzy-find a file under the current directory and open it in VS Code.
function global:fo {
    if (-not (Test-ProfileCommand "code" "Install VS Code and add its CLI to PATH.")) { return }
    if (-not (Test-ProfileCommand "fd" "Install fd, for example: winget install sharkdp.fd")) { return }
    if (-not (Test-ProfileCommand "fzf" "Install fzf, for example: winget install junegunn.fzf")) { return }
    $file = fd -t f | fzf
    if ($file) { code $file }
}

# fz: fuzzy-find a directory under the current directory and cd into it.
function global:fz {
    if (-not (Test-ProfileCommand "fd" "Install fd, for example: winget install sharkdp.fd")) { return }
    if (-not (Test-ProfileCommand "fzf" "Install fzf, for example: winget install junegunn.fzf")) { return }
    $dir = fd -t d | fzf
    if ($dir) { Set-Location -LiteralPath $dir }
}

# -----------------------------
# History cleanup
# -----------------------------
# Removes matching commands from the current session history and the persistent
# PSReadLine history file. Useful when a typo keeps appearing in suggestions.
function global:forget {
    <#
    .SYNOPSIS
        Removes a specific typo from PowerShell history and suggestions.

    .DESCRIPTION
        Deletes the specified string from the current session's history
        and scrubs it from the persistent PSReadLine history file.

    .PARAMETER Typo
        The exact text or typo you want to remove (e.g., "clear]").

    .EXAMPLE
        forget "clear]"
    #>
    param(
        [Parameter(Mandatory=$true)]
        [string]$Typo
    )

    # Remove matching commands from this session.
    $history = Get-History | Where-Object { $_.CommandLine -match [regex]::Escape($Typo) }
    if ($history) {
        Clear-History -Id $history.Id
        Write-Host "Removed '$Typo' from current session." -ForegroundColor Cyan
    }

    # Remove matching lines from the persistent history file.
    if (-not (Get-Command Get-PSReadLineOption -ErrorAction SilentlyContinue)) { return }
    $path = (Get-PSReadLineOption).HistorySavePath
    if (Test-Path -LiteralPath $path) {
        $content = Get-Content -LiteralPath $path
        # Filter out lines that contain the typo
        $newContent = $content | Where-Object { $_ -notmatch [regex]::Escape($Typo) }
        Set-Content -LiteralPath $path -Value @($newContent)
        Write-Host "Scrubbed '$Typo' from history file." -ForegroundColor Green
    }

    Write-Host "Note: You may need to restart PowerShell for the suggestion to disappear completely." -ForegroundColor Yellow
}

# -----------------------------
# Directory listing
# -----------------------------
# Replace the default PowerShell ls alias with eza-based versions.
# ls: compact listing, ll: detailed listing, lt/tree: 3-level tree.
Remove-Alias -Name ls -Scope Global -Force -ErrorAction SilentlyContinue

function global:ls {
    if (Test-ProfileCommand "eza" "Install eza, for example: winget install eza-community.eza") {
        eza --icons --group-directories-first $args
        return
    }
    Get-ChildItem @args
}

function global:ll {
    if (Test-ProfileCommand "eza" "Install eza, for example: winget install eza-community.eza") {
        eza -lh --icons --group-directories-first $args
        return
    }
    Get-ChildItem @args
}

function global:lt {
    if (-not (Test-ProfileCommand "eza" "Install eza, for example: winget install eza-community.eza")) { return }
    eza --icons --tree --level=3 --group-directories-first $args
}
Set-Alias -Name 'tree' -Value lt -Scope Global -Force

# -----------------------------
# FZF integration
# -----------------------------
# PSFzf wires fzf into PSReadLine:
#   Ctrl+t : select a file/path
#   Ctrl+r : fuzzy-search command history
#   Alt+c  : fuzzy-select a directory and cd into it
if ((Get-Module -Name PSReadLine) -and (Get-Command fzf -ErrorAction SilentlyContinue) -and
    (Get-Module -ListAvailable -Name PSFzf)) {
    Import-Module PSFzf -Global
    Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' `
                    -PSReadlineChordReverseHistory 'Ctrl+r' `
                    -PSReadlineChordSetLocation 'Alt+c'
}

function global:gsw {
<#
.SYNOPSIS
    Interactively select and checkout a git branch using fzf.

.DESCRIPTION
    Lists local and remote Git branches, removes the origin prefix,
    passes the list to fzf for fuzzy search, and checks out the selected branch.

.EXAMPLE
    gsw
#>
    if (-not (Test-ProfileCommand "git" "Install Git for Windows.")) { return }
    if (-not (Test-ProfileCommand "fzf" "Install fzf with: winget install junegunn.fzf")) { return }

    $selected = git branch -a --format='%(refname:short)' |
        ForEach-Object { $_ -replace '^origin/', '' } |
        Select-Object -Unique |
        fzf --prompt="Select branch > "

    if ($selected) {
        git checkout $selected
    }
}

# -----------------------------
# Colors, prompt, and directory jumping
# -----------------------------
# vivid generates LS_COLORS used by eza. Try themes such as molokai, nord,
# dracula, or snazzy.
if (Get-Command vivid -ErrorAction SilentlyContinue) {
    $env:LS_COLORS = vivid generate molokai
}

$ompThemePath = Join-Path $PSScriptRoot 'my_custom_theme.omp.json'
if ((Get-Command oh-my-posh -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $ompThemePath)) {
    $ompInit = oh-my-posh init pwsh --config $ompThemePath | Out-String
    if ($LASTEXITCODE -eq 0 -and $ompInit) { Invoke-Expression $ompInit }
}

if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    $zoxideInit = zoxide init powershell | Out-String
    if ($LASTEXITCODE -eq 0 -and $zoxideInit) { Invoke-Expression $zoxideInit }
}


# -----------------------------
# Agent skills
# -----------------------------
# skills: browse invocation settings; also accepts status, sync, set, etc.
function global:skills {
    $skillsScript = Join-Path $HOME '.agents/skills.ps1'
    if (Test-Path -LiteralPath $skillsScript -PathType Leaf) {
        & $skillsScript @args
        return
    }
    Write-Warning "The optional agent skills script was not found at $skillsScript."
}
