# 02 — Prerequisites and Installation

> Status: **Validated on the reference workstation (2026-12-07)** — macOS 27.2.1, Apple Silicon (M3 Max, arm64).
> Windows PowerShell alternatives are provided; they are **not yet independently reproduced** on Windows.

## 2.1 Required accounts and permissions

| Item | Requirement | Why |
|---|---|---|
| Azure subscription | Dedicated lab subscription (or one where you may create 3 new resource groups) | All lab resources |
| Azure role | **Owner** on the subscription, or Contributor + Role Based Access Control Administrator | Create resources and assign roles to CI/CD identities |
| Microsoft Entra role | **Application Administrator** (or Cloud Application Administrator) | App registrations (Orders API audience, API Center portal), admin consent |
| GitHub account | Personal account or organization where you can create a repository | Source of truth + GitHub Actions |
| GitHub plan | **Public repo on Free**, or private repo on GitHub Enterprise Cloud for environment approvals | See doc 14 §14.4 |

## 2.2 Tool inventory (reference build)

| Tool | Version used | Required? | Install method used |
|---|---|---|---|
| Azure CLI | 2.90.0 | Yes | pre-installed (Homebrew) |
| Azure CLI extension `apic-extension` | 1.1.0 (stable) | Yes (API Center) | `az extension add` |
| Git | 2.50.1 (Apple Git-155) | Yes | pre-installed (Xcode CLT) |
| GitHub CLI | 2.102.0 | Yes | pre-installed (Homebrew) |
| Terraform | **1.17.3** | Yes | **official HashiCorp release zip** (see 2.4.3) |
| .NET SDK | 10.0.403 | Yes | pre-installed (Homebrew) |
| Node.js / npm | 24.21.0 / 11.19.0 | Yes (APIOps CLI needs Node ≥ 22, Spectral) | pre-installed (Homebrew) |
| jq | 1.7.1 | Yes (scripts) | pre-installed (macOS) |
| Pandoc | **3.14** | Only for DOCX/PDF generation | `brew install pandoc` |
| Visual Studio Code | Insiders build present | Recommended | — |
| Docker | not installed | Not required | — |

Project-local tools (installed later with pinned versions in `package.json` / lock file, no global install):
`@azure-tools/apiops-cli` 1.0.5, `@stoplight/spectral-cli` 6.17.1; oasdiff 1.42.0 (release binary); APIOps Toolkit v7.0.4 (release binaries).

## 2.3 Step 1 — Inspect the workstation (read-only)

- **Objective:** know what is installed before changing anything; never upgrade tools other projects depend on.
- **Directory:** repository root.

```bash
./scripts/prerequisites/check-environment.sh
```
PowerShell equivalent:
```powershell
$PSVersionTable.PSVersion; [System.Environment]::OSVersion; $env:PROCESSOR_ARCHITECTURE
foreach ($t in 'az','git','gh','terraform','node','npm','dotnet','pandoc') {
  $c = Get-Command $t -ErrorAction SilentlyContinue; "{0,-10} {1}" -f $t, ($(if ($c) { $c.Source } else { 'NOT INSTALLED' }))
}
```
**Expected:** a table of tools/versions plus the current Azure/GitHub CLI context. **Actual:** see `docs/Implementation-Journal.md` J-0.1.

## 2.4 Step 2 — Install missing tools (macOS, Apple Silicon)

### 2.4.1 Homebrew safety settings
Prevent Homebrew from upgrading unrelated, already-installed packages during an install:
```bash
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_UPGRADE=1 HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1
```

### 2.4.2 Core tools (only if missing)
```bash
brew install azure-cli gh node@22 jq        # skip any tool that is already installed
brew install --cask dotnet-sdk               # or: brew install dotnet  (reference build used the dotnet formula, 10.0.403)
brew install pandoc                          # optional: DOCX/PDF generation
```
**Actual (pandoc):** `/opt/homebrew/Cellar/pandoc/3.14` installed with dependency `gmp 6.3.0`; `pandoc --version` → `pandoc 3.14`.

### 2.4.3 Terraform

**Option A — Homebrew (HashiCorp tap):**
```bash
brew tap hashicorp/tap
brew trust --formula hashicorp/tap/terraform     # Homebrew 7+ refuses formulae from untrusted taps
brew install hashicorp/tap/terraform
```

**Option B — Official release binary with checksum verification (used in the reference build):**
```bash
V=1.17.3; T=$(mktemp -d); cd "$T"
curl -sSfLO https://releases.hashicorp.com/terraform/${V}/terraform_${V}_darwin_arm64.zip
curl -sSfLO https://releases.hashicorp.com/terraform/${V}/terraform_${V}_SHA256SUMS
grep "terraform_${V}_darwin_arm64.zip" terraform_${V}_SHA256SUMS | shasum -a 256 -c -
unzip -q terraform_${V}_darwin_arm64.zip terraform
codesign --verify --strict terraform && codesign -dv terraform 2>&1 | grep TeamIdentifier
mkdir -p ~/.local/bin && install -m 0755 terraform ~/.local/bin/terraform
cd - && rm -rf "$T"
export PATH="$HOME/.local/bin:$PATH"        # or: source scripts/setup/lab-shell.sh
terraform version
```
For full supply-chain verification also verify the GPG signature of `SHA256SUMS` (`terraform_${V}_SHA256SUMS.sig`) with HashiCorp's public key
(https://www.hashicorp.com/security). GPG was not installed on the reference workstation; checksum + Apple code signature were verified.

**Actual (reference build):**
| Check | Result |
|---|---|
| Option A | `brew trust` succeeded, but `brew install` failed: **`Error: Your Command Line Tools are too outdated.`** (installed CLT 26.6; Homebrew requires CLT for Xcode 27.0). Updating CLT needs `sudo` and is a system-wide change → not done. |
| SHA-256 | `terraform_1.17.3_darwin_arm64.zip: OK` (`1ec81869…f22d184`) |
| Code signature | valid, `TeamIdentifier=D38WU7D763` (HashiCorp) |
| `terraform version` | `Terraform v1.17.3 on darwin_arm64` |

### 2.4.4 Azure CLI extension for API Center
```bash
az extension add --name apic-extension          # stable (reference build: 1.1.0)
az extension list -o table
```
**Actual:** `az extension add --name apic-extension --version 1.2.0b3` → `ERROR: Version '1.2.0b3' not found` (preview versions
require `--allow-preview true`). The stable **1.1.0** was installed (subgroups: `api`, `environment`, `metadata`).
Note: `az apic integration create apim` (APIM → API Center link) exists only in the **1.2.0b3 preview**; doc 09 covers the options.

## 2.5 Step 3 — Isolated CLI profiles and the lab shell

If your workstation is also used for other tenants/GitHub accounts, give the lab its own CLI profiles so logins never collide:

```bash
cp config/lab.env.example config/lab.env      # git-ignored; fill in your values
# in config/lab.env:
#   AZURE_CONFIG_DIR="$HOME/.azure-apilab"
#   GH_CONFIG_DIR="$HOME/.config/gh-apilab"
source scripts/setup/lab-shell.sh             # run in every new terminal
```
**Actual:** `Lab shell ready: LAB_ROOT=… AZURE_CONFIG_DIR=~/.azure-apilab GH_CONFIG_DIR=~/.config/gh-apilab`.

PowerShell equivalent:
```powershell
$env:AZURE_CONFIG_DIR = "$HOME\.azure-apilab"
$env:GH_CONFIG_DIR    = "$HOME\.config\gh-apilab"
$env:PATH = "$HOME\.local\bin;$env:PATH"
```

## 2.6 Step 4 — Sign in and verify the context

```bash
az login --tenant <tenant-domain>                    # browser; or add --use-device-code
gh auth login --hostname github.com --git-protocol https --web -s workflow,read:user,user:email
./scripts/setup/verify-context.sh
```
**Expected:** five `[OK]` lines and `Context verification passed.` **Actual:** `evidence/phase-0/verify-context-output.txt`.

## 2.7 Windows (PowerShell) installation

```powershell
winget install --id Microsoft.AzureCLI -e
winget install --id GitHub.cli -e
winget install --id Git.Git -e
winget install --id Hashicorp.Terraform -e --version 1.17.3
winget install --id Microsoft.DotNet.SDK.10 -e
winget install --id OpenJS.NodeJS.LTS -e
winget install --id jqlang.jq -e
winget install --id JohnMacFarlane.Pandoc -e
az extension add --name apic-extension
```
The lab's Bash scripts run in **Git Bash** or **WSL**; PowerShell equivalents are shown in each guide where practical.

## 2.8 Troubleshooting

| Error | Cause | Fix |
|---|---|---|
| `Refusing to load formula hashicorp/tap/terraform from untrusted tap` | Homebrew 7 tap trust | `brew trust --formula hashicorp/tap/terraform` |
| `Your Command Line Tools are too outdated` | Old Xcode CLT | Update CLT via Software Update (needs admin), or use Option B |
| `Version '…b3' not found for extension` | Preview extension versions hidden | add `--allow-preview true` (only if the preview feature is needed) |
| `terraform: command not found` after Option B | `~/.local/bin` not on PATH | `source scripts/setup/lab-shell.sh` |
| `Recv failure: Socket is not connected` for nuget.org / npmjs.org | Network policy/proxy | Use your organization's approved package feed |

## 2.9 Rollback
- Terraform (Option B): `rm ~/.local/bin/terraform`. (Option A): `brew uninstall terraform && brew untap hashicorp/tap`.
- Pandoc: `brew uninstall pandoc gmp` (only if `gmp` is not used by anything else: `brew uses --installed gmp`).
- Extension: `az extension remove --name apic-extension`.
- Isolated profiles: `rm -rf ~/.azure-apilab ~/.config/gh-apilab` (signs the lab out).
