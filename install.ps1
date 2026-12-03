<#
  Android Privacy — one-line installer for Windows
    irm https://raw.githubusercontent.com/gpsn0w/android-privacy/main/install.ps1 | iex

  (c) 2026 Gabriel Zhechev (gpsn0w). All Rights Reserved. See LICENSE.

  Checks for ADB (offers to install via winget/choco/scoop), then downloads
  the toolkit and runs it. No root. Keeps Google Play Services working.
#>

$ErrorActionPreference = 'Stop'

# --- where the toolkit lives (edit if you fork it) -------------------------
$Repo   = if ($env:APRIV_REPO)   { $env:APRIV_REPO }   else { 'gpsn0w/android-privacy' }
$Branch = if ($env:APRIV_BRANCH) { $env:APRIV_BRANCH } else { 'main' }
$Raw    = "https://raw.githubusercontent.com/$Repo/$Branch/android-privacy.ps1"

Clear-Host
@"

   ____                _      _  _   _         _
  |  _ \  _ __   ___  (_)  __| || \ | |  __ _ | |_    ___   _ __
  | | | || '__| / _ \ | | / _`` ||  \| | / _`` || __|  / _ \ | '__|
  | |_| || |   | (_) || || (_| || |\  || (_| || |_  | (_) || |
  |____/ |_|    \___/ |_| \__,_||_| \_| \__,_| \__|  \___/ |_|

      [ Universal Android Privacy Tool ] v2.0
                  Made by gpsn0w & Claude
                      Keep Privacy First
  ============================================================
"@ | Write-Host
Write-Host ""

function Have ($c) { [bool](Get-Command $c -ErrorAction SilentlyContinue) }

# --- ensure adb ------------------------------------------------------------
if (-not (Have 'adb')) {
  Write-Host "[!] ADB not found on this system." -ForegroundColor Yellow
  $yn = Read-Host "    Install ADB now? [y/N]"
  if ($yn -match '^(y|yes)$') {
    Write-Host ""
    if (Have 'winget') {
      Write-Host "[*] Installing via winget..."
      winget install --id Google.PlatformTools -e --accept-source-agreements --accept-package-agreements
    } elseif (Have 'choco') {
      Write-Host "[*] Installing via Chocolatey..."
      choco install adb -y
    } elseif (Have 'scoop') {
      Write-Host "[*] Installing via Scoop..."
      scoop install adb
    } else {
      Write-Host "[!] No winget/choco/scoop found. Install ADB manually:" -ForegroundColor Yellow
      Write-Host "    https://developer.android.com/tools/releases/platform-tools"
      Write-Host "    Extract the ZIP and add the folder to your PATH, then re-run this."
      return
    }
    # winget/choco may not refresh PATH in this session
    if (-not (Have 'adb')) {
      Write-Host ""
      Write-Host "[+] ADB installed, but not on PATH in this window yet." -ForegroundColor Yellow
      Write-Host "    Close and reopen PowerShell, then run this one-liner again."
      return
    }
    Write-Host "[+] ADB installed!" -ForegroundColor Green
    Write-Host ""
  } else {
    Write-Host "[!] ADB is required. Aborting." -ForegroundColor Yellow
    return
  }
}

# --- download the toolkit and run it ---------------------------------------
Write-Host "[*] Loading Android Privacy..."
Write-Host ""
try {
  $script = (Invoke-WebRequest -UseBasicParsing -Uri $Raw).Content
} catch {
  Write-Host "[!] Download failed. Check your connection or the repo URL:" -ForegroundColor Red
  Write-Host "    $Raw"
  return
}
if (-not $script) {
  Write-Host "[!] Empty download from $Raw" -ForegroundColor Red
  return
}
# Run the menu in this session
Invoke-Expression $script
