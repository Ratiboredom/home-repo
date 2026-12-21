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
function global:pshelp {
    @'
PowerShell shortcuts

Keys
  Alt+c                    Pick an immediate subfolder or ..
  Alt+Shift+c              Pick a subfolder recursively
  Ctrl+t                   Pick a file or path
  Ctrl+r                   Search command history
  Alt+RightArrow           Move forward one word

Commands
  config / psconfig        Edit the shared profile
  theme / styles           Edit the prompt theme (also ompconfig, omp-config, omp-styles)
  pull-home                Pull home-repo from any folder
  reload / ps-reload       Reload the profile in this shell
  fo / fz                  Pick a file to open or a folder to enter
  gsw                      Pick and check out a Git branch
  z / zi                   Jump to a frequently used folder with zoxide
  ls / ll / lt / tree      List files or show a directory tree
  open-history             Open persistent command history
  forget "text"            Remove history lines containing text
  e                        Open Windows Explorer
  np                       Open Notepad++
  skills                   Run the optional local agent skills script
  which                    Print a command path or PowerShell binding
  pshelp                   Show this list
'@
}

# np: opens Notepad++; e: opens Windows Explorer.
Set-Alias -Name np -Value "notepad++" -Scope Global
Set-Alias -Name e -Value "explorer" -Scope Global
# Remove the earlier profile alias when reloading an existing session.
$whichAlias = Get-Alias -Name which -Scope Global -ErrorAction SilentlyContinue
if ($whichAlias -and $whichAlias.Definition -eq 'Get-Command') {
    Remove-Alias -Name which -Scope Global
}

function global:which {
    param(
        [Parameter(Mandatory, Position = 0)]
        [string[]]$Name,

        [switch]$All
    )

    foreach ($command in (Get-Command -Name $Name -All:$All)) {
        if ($command.CommandType -in 'Application', 'ExternalScript') {
            $command.Path
        } elseif ($command.CommandType -eq 'Alias') {
            "$($command.Name) -> $($command.Definition)"
        } else {
            "$($command.Name) ($($command.CommandType))"
        }
    }
}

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


function global:pull-home {
    if (-not (Test-ProfileCommand 'git' 'Add Git to PATH.')) { return }

    $repoRoot = Split-Path -Parent $PSScriptRoot
    git -C $repoRoot pull --ff-only
}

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
#   Alt+c       : pick an immediate subfolder
#   Alt+Shift+c : pick a directory recursively
if ((Get-Module -Name PSReadLine) -and (Get-Command fzf -ErrorAction SilentlyContinue) -and
    (Get-Module -ListAvailable -Name PSFzf)) {
    Import-Module PSFzf -Global
    Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' `
                    -PSReadlineChordReverseHistory 'Ctrl+r'

    Set-PSReadLineKeyHandler -Chord 'Alt+c' -BriefDescription 'PickImmediateSubfolder' -ScriptBlock {
        Invoke-ProfileFolderPicker
    }

    # PSReadLine uses uppercase C for the shifted chord.
    Set-PSReadLineKeyHandler -Chord 'Alt+C' -BriefDescription 'PickSubfolderRecursively' -ScriptBlock {
        Invoke-ProfileFolderPicker -Recurse
    }
}

function global:Invoke-ProfileFolderPicker {
    param([switch]$Recurse)

    $location = Get-Location
    if ($location.Provider.Name -ne 'FileSystem') { return }

    $directories = if ($Recurse -and (Get-Command fd -ErrorAction SilentlyContinue)) {
        fd --type directory --color never
    } else {
        if (-not $Recurse) {
            $parent = Resolve-Path -LiteralPath '..' -ErrorAction SilentlyContinue
            if ($parent -and $parent.ProviderPath -ne $location.ProviderPath) { '..' }
        }
        Get-ChildItem -LiteralPath . -Directory -Name -Recurse:$Recurse
    }

    $selected = if ($directories) {
        # Reserve three rows for the path, result count, and search prompt.
        $pickerHeight = [Math]::Min($directories.Count + 3, 12)
        $directories |
            Invoke-Fzf -Header $location.ProviderPath -Height $pickerHeight |
            Select-Object -First 1
    }
    $previousEncoding = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = [Text.Encoding]::UTF8

        if ($selected) {
            $line = $null
            $cursor = 0
            [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
            if (-not $line) {
                # Submit a visible command and target the exact folder path.
                $argument = if ($selected -eq '..') {
                    '..'
                } else {
                    $path = Join-Path . $selected
                    "'" + ($path -replace "['\u2018\u2019]", '$&$&') + "'"
                }
                $command = 'Set-Location -LiteralPath'
                if ((Get-Alias -Name z -ErrorAction SilentlyContinue).Definition -eq '__zoxide_z') {
                    $command = 'z'
                }
                [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
                [Microsoft.PowerShell.PSConsoleReadLine]::Insert("$command $argument")
                [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
                return
            }

            Set-Location -LiteralPath $selected
        }

        if (-not $directories) {
            Write-Host "`nNo subfolders to pick."
        }
        [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
    } finally {
        [Console]::OutputEncoding = $previousEncoding
    }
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
