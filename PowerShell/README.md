# PowerShell setup

Requires Windows, PowerShell 7.4+, Git and VS Code (`git` and `code` on PATH), and WinGet for dependency installation.

## Install on each PC

From the repo root in PowerShell 7, run:

```powershell
.\PowerShell\Setup.ps1
```

- `-ReplaceProfile` backs up an existing profile as a timestamped `.bak` and replaces it. Copy the backup over the loader to restore it.
- `-ProfileOnly` skips dependency installation. `-WhatIf` previews setup.
- On a personal PC where script execution is disabled, use `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`. On a managed PC, follow your organization’s policy. [PowerShell execution policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies)

Setup installs missing Oh My Posh, fzf, fd, eza, vivid, and zoxide with WinGet. It also installs PSFzf from PowerShell Gallery and Microsoft's PowerShell extension for VS Code (`ms-vscode.PowerShell`). See [Setup.ps1](Setup.ps1) for the package IDs.

Open a new terminal after setup. For prompt and listing icons, run `oh-my-posh font install meslo` once and select **MesloLGM Nerd Font** in your terminal. In VS Code, set `terminal.integrated.fontFamily`. [Oh My Posh font setup](https://ohmyposh.dev/docs/installation/fonts)

## How it works

Setup writes a loader to `$PROFILE.CurrentUserCurrentHost` that points to [Profile.ps1](Profile.ps1) in the local checkout. PowerShell chooses the loader path for each PC and host. The profile uses `$PSScriptRoot` for [the theme](my_custom_theme.omp.json), `$HOME` for user files, and PATH for tools. Put machine-specific paths in local environment variables when a helper needs them.

A regular VS Code terminal running PowerShell 7 uses the same ConsoleHost loader. For the PowerShell extension's separate Integrated Console, run setup there with `-ProfileOnly`. If you move the repo, rerun setup with `-ProfileOnly -ReplaceProfile`.

## Edit and sync

Use `config` to open the tracked profile and `theme` to open the prompt theme. Add shared helpers to `Profile.ps1` using `function global:Name` so they stay available after `reload`. Keep personal paths and credentials out of Git.

Commit and push from one PC. On the other PC, run `pull-home` from any directory to pull with `--ff-only`, then run `reload` to apply profile changes. On a PC that has yet to load this helper, use `git pull` from the repo root, then `reload` once. Open a new PowerShell session when a helper was removed.

`Alt+c` picks an immediate subfolder or `..` to go up. `Alt+Shift+c` searches recursively. Both show the full current path and display the navigation command at an empty prompt. Run `pshelp` for the shortcut list. The optional `np` alias expects Notepad++ on PATH, and `skills` expects `$HOME\.agents\skills.ps1`.
