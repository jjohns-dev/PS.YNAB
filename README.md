# PS.YNAB

[![CI](https://github.com/jjohns-dev/PS.YNAB/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/jjohns-dev/PS.YNAB/actions/workflows/ci.yml)
[![PSScriptAnalyzer](https://github.com/jjohns-dev/PS.YNAB/actions/workflows/pssa-sarif.yml/badge.svg?branch=main)](https://github.com/jjohns-dev/PS.YNAB/actions/workflows/pssa-sarif.yml)
[![Release](https://img.shields.io/github/v/release/jjohns-dev/PS.YNAB)](https://github.com/jjohns-dev/PS.YNAB/releases/latest)
[![License](https://img.shields.io/github/license/jjohns-dev/PS.YNAB)](LICENSE)
[![PowerShell](https://img.shields.io/badge/PowerShell-7.4%2B-5391FE?logo=powershell&logoColor=white)](https://github.com/PowerShell/PowerShell)

A PowerShell module wrapping the [YNAB API](https://api.ynab.com). Its first consumer is a daily spending-anomaly alerter.

> **Status:** early development. Functions land one PR at a time, following the plan in [#1](https://github.com/jjohns-dev/PS.YNAB/issues/1).

## Requirements

- PowerShell 7.4+
- A YNAB personal access token or OAuth application, from [Developer Settings](https://app.ynab.com/settings/developer).

## Install

From the [PowerShell Gallery](https://www.powershellgallery.com/packages/PS.YNAB), from version 0.3.1:

```powershell
Install-PSResource -Name PS.YNAB
```

Or from a clone:

```powershell
git clone https://github.com/jjohns-dev/PS.YNAB.git
Import-Module ./PS.YNAB/PS.YNAB.psd1
```

## Functions

The exported functions are listed in `FunctionsToExport` in [PS.YNAB.psd1](PS.YNAB.psd1). Once the module is imported, list them with `Get-Command -Module PS.YNAB` and read each one's help with `Get-Help <name> -Full`.

## Connecting

Start each session with your personal access token. The module never stores the token; you supply it as a `SecureString` from wherever you keep it:

```powershell
# FROM A SECRETMANAGEMENT VAULT
Connect-Ynab -Token (Get-Secret -Name YnabToken)

# OR TYPED AT A PROMPT
Connect-Ynab -Token (Read-Host -Prompt 'YNAB token' -AsSecureString)
```

Never assign the token to a variable as a plain string (`$token = '...'`): PSReadLine saves that line to its history file. `Disconnect-Ynab` clears the token from the session.

For an unattended job, connect with a read-only [OAuth application](docs/design.md#oauth-app-read-only-shipped) instead. Authorize once in the browser, saving each new refresh token as YNAB issues it, then resume from the saved token in later runs:

```powershell
$app = @{
    ClientId     = Get-Secret -Name YnabOAuthClientId -AsPlainText
    ClientSecret = Get-Secret -Name YnabOAuthClientSecret
}
$save = { param ($Refresh) Set-Secret -Name YnabRefreshToken -Secret $Refresh.RefreshToken }

# ONCE, INTERACTIVELY
Connect-Ynab @app -OnTokenRefresh $save

# EACH LATER RUN
$ErrorActionPreference = 'Stop'
Connect-Ynab @app -RefreshToken (Get-Secret -Name YnabRefreshToken) -OnTokenRefresh $save
```

`Get-Help Connect-Ynab -Full` covers out-of-band authorization, other redirect URIs and what happens when saving fails.

Commands that take a `-PlanId` default to `last-used`. To work with a specific plan, set a default in your profile:

```powershell
$PSDefaultParameterValues['*-Ynab*:PlanId'] = '<plan-id>'
```

A misspelled key is ignored silently, so check it with `$PSDefaultParameterValues` if commands return data from the wrong plan.

## Development

The module's design rules, auth model and API facts are in [docs/design.md](docs/design.md). The build runs from the shared harness in [`pwsh-module-ci`](https://github.com/jjohns-dev/pwsh-module-ci); see [CONTRIBUTING.md](CONTRIBUTING.md#running-the-build-locally).

## License

[MIT](LICENSE)
