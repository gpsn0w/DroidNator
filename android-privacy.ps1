<#
  android-privacy.ps1 — universal, no-root Android debloat & privacy hardening
  ---------------------------------------------------------------------------
  (c) 2026 Gabriel Zhechev (gpsn0w) — https://github.com/gpsn0w/DroidNator
  All Rights Reserved. Unauthorized copying, modification, or redistribution
  of this file, in whole or in part, is strictly prohibited. See LICENSE.
  ---------------------------------------------------------------------------
  Windows (PowerShell) port of android-privacy.sh.
  Works on ANY phone over ADB (USB), no root, no unlocked bootloader.
  KEEPS Google Play Services / Play Store / Pay / notifications working.

  Run it:   .\android-privacy.ps1           (interactive menu)
  Or:       .\android-privacy.ps1 debloat all
#>

$ErrorActionPreference = 'Stop'
$ADB = if ($env:ADB) { $env:ADB } else { 'adb' }
$BackupDir = if ($env:BACKUP_DIR) { $env:BACKUP_DIR } else { Join-Path $HOME '.android-privacy' }
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null

# --- UI helpers ------------------------------------------------------------
function OK   ($m){ Write-Host "  " -NoNewline; Write-Host "OK " -ForegroundColor Green -NoNewline; Write-Host $m }
function Bad  ($m){ Write-Host "  " -NoNewline; Write-Host "x  " -ForegroundColor Red   -NoNewline; Write-Host $m }
function Warn ($m){ Write-Host "! $m" -ForegroundColor Yellow }
function Head ($m){ Write-Host ""; Write-Host ("> " + $m) -ForegroundColor Cyan }
function Banner {
@"

   ____                _      _  _   _         _
  |  _ \  _ __   ___  (_)  __| || \ | |  __ _ | |_    ___   _ __
  | | | || '__| / _ \ | | / _`` ||  \| | / _`` || __|  / _ \ | '__|
  | |_| || |   | (_) || || (_| || |\  || (_| || |_  | (_) || |
  |____/ |_|    \___/ |_| \__,_||_| \_| \__,_| \__|  \___/ |_|
"@ | Write-Host
  Write-Host ""
  Write-Host "      [ Universal Android Privacy Tool ] v2.0"
  Write-Host "            Made by gpsn0w & Claude"
  Write-Host "                Keep Privacy First"
  Write-Host "  ============================================================"
}

# --- package lists ---------------------------------------------------------
# Never touched (so Google keeps working): gms, vending, gsf, ims — absent below.
$GOOGLE = @(
  'com.google.android.apps.maps','com.google.android.apps.youtube.music',
  'com.google.android.youtube','com.google.android.apps.photos',
  'com.google.android.apps.docs','com.google.android.apps.magazines',
  'com.google.android.videos','com.google.android.apps.books',
  'com.google.android.keep','com.google.android.apps.tachyon',
  'com.google.android.apps.googleassistant','com.google.android.apps.nbu.paisa.user',
  'com.google.android.feedback','com.google.android.apps.turbo',
  'com.google.android.marvin.talkback','com.google.android.apps.wellbeing',
  'com.google.android.googlequicksearchbox','com.google.android.apps.subscriptions.red',
  'com.google.android.apps.restore'
)
$OEM = @(
  'com.samsung.android.bixby.agent','com.samsung.android.bixby.wakeup',
  'com.samsung.android.app.spage','com.samsung.android.bixbyvision.framework',
  'com.samsung.android.visionintelligence','com.samsung.android.scloud',
  'com.samsung.android.samsungpass','com.samsung.android.game.gamehome',
  'com.samsung.android.game.gametools','com.samsung.android.game.gos',
  'com.sec.android.app.samsungapps','com.samsung.android.app.tips',
  'com.samsung.android.rubin.app','com.samsung.android.privateshare',
  'com.samsung.android.kidsinstaller','com.samsung.android.mdx',
  'com.facebook.services','com.facebook.system','com.facebook.appmanager','com.facebook.katana',
  'com.miui.analytics','com.miui.msa.global','com.xiaomi.mipicks','com.miui.cleanmaster',
  'com.miui.player','com.miui.video','com.miui.videoplayer','com.mi.globalbrowser',
  'com.miui.bugreport','com.xiaomi.glgm','com.miui.cloudservice','com.miui.cloudbackup',
  'com.heytap.cloud','com.coloros.gallery3d','com.oplus.games'
)
$SOCIAL = @(
  'com.facebook.katana','com.facebook.orca','com.instagram.android','com.whatsapp',
  'com.spotify.music','com.netflix.mediaclient','com.amazon.appmanager',
  'com.amazon.mShop.android.shopping','com.linkedin.android','com.tiktok.musically',
  'com.ss.android.ugc.trill'
)

$HardPerms = @(
  'android.permission.ACCESS_FINE_LOCATION','android.permission.ACCESS_COARSE_LOCATION',
  'android.permission.ACCESS_BACKGROUND_LOCATION','android.permission.CAMERA',
  'android.permission.RECORD_AUDIO','android.permission.READ_CONTACTS',
  'android.permission.WRITE_CONTACTS','android.permission.READ_SMS',
  'android.permission.SEND_SMS','android.permission.RECEIVE_SMS',
  'android.permission.READ_CALL_LOG','android.permission.READ_PHONE_STATE',
  'android.permission.READ_CALENDAR','android.permission.BODY_SENSORS',
  'android.permission.ACTIVITY_RECOGNITION','android.permission.READ_EXTERNAL_STORAGE'
)

$DialerPkg = 'io.github.securephoneapps.securedialer'
$DialerApkUrl = if ($env:DIALER_APK_URL) { $env:DIALER_APK_URL } else { 'https://github.com/gpsn0w/DroidNator/releases/latest/download/SecureDialer-debug.apk' }

# key, Name, package, source(play/fdroid), description
# spec: direct:<url> | gh:<owner>/<repo>:<hint> | fdroid:<pkg>  (see Resolve-ApkUrl)
$Apps = @(
  @{ key='signal';  name='Signal';       pkg='org.thoughtcrime.securesms';     spec='direct:https://updates.signal.org/android/latest.apk'; desc='Encrypted chat & calls (SMS/WhatsApp replacement)' },
  @{ key='rethink'; name='RethinkDNS';   pkg='com.celzero.bravedns';           spec='gh:celzero/rethink-app:universal'; desc='No-root firewall + encrypted DNS, per-app block' },
  @{ key='shelter'; name='Shelter';      pkg='net.typeblog.shelter';           spec='fdroid:net.typeblog.shelter'; desc='Work-profile sandbox for snoopy apps (no ADB)' },
  @{ key='island';  name='Island';       pkg='com.oasisfeng.island.fdroid';    spec='fdroid:com.oasisfeng.island.fdroid'; desc='App isolation / freeze (Insular, the F-Droid build)' },
  @{ key='maps';    name='Organic Maps'; pkg='app.organicmaps';                spec='gh:organicmaps/organicmaps:web'; desc='Offline maps (Google Maps replacement)' },
  @{ key='aegis';   name='Aegis';        pkg='com.beemdevelopment.aegis';      spec='gh:beemdevelopment/Aegis:'; desc='2FA authenticator (Google Authenticator replacement)' }
)

function Spec-Label ($spec) {
  switch -Wildcard ($spec) {
    'direct:*' { 'official' }
    'gh:*'     { 'github' }
    'fdroid:*' { 'f-droid' }
    default    { '?' }
  }
}

function Resolve-ApkUrl ($spec) {
  if ($spec -like 'direct:*') {
    return $spec.Substring(7)
  }
  elseif ($spec -like 'gh:*') {
    $rest = $spec.Substring(3)
    $repo = $rest.Split(':')[0]
    $hint = ''
    if ($rest -match ':') { $hint = $rest.Substring($repo.Length + 1) }
    try {
      $rel = Invoke-RestMethod -UseBasicParsing -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent'='droidnator'; 'Accept'='application/vnd.github+json' }
    } catch { return $null }
    $apks = @($rel.assets | Where-Object { $_.name -like '*.apk' } | ForEach-Object { $_.browser_download_url })
    if ($apks.Count -eq 0) { return $null }
    if ($hint) {
      $hit = $apks | Where-Object { $_ -match [regex]::Escape($hint) } | Select-Object -First 1
      if ($hit) { return $hit }
    }
    $hit = $apks | Where-Object { $_ -match 'universal|all|web' } | Select-Object -First 1
    if ($hit) { return $hit }
    return $apks[0]
  }
  elseif ($spec -like 'fdroid:*') {
    $pkg = $spec.Substring(7)
    try {
      $html = Invoke-WebRequest -UseBasicParsing -Uri "https://f-droid.org/en/packages/$pkg/"
    } catch { return $null }
    $m = [regex]::Match($html.Content, '/repo/[^"]+\.apk')
    if ($m.Success) { return "https://f-droid.org$($m.Value)" }
    return $null
  }
  return $null
}

# --- adb helpers -----------------------------------------------------------
function Die ($m){ Write-Host "ERROR: $m" -ForegroundColor Red; exit 1 }

function Adb { & $ADB @args }

function Need-Adb {
  if (-not (Get-Command $ADB -ErrorAction SilentlyContinue)) {
    Die "adb not found. Install Android platform-tools (or run install.ps1)."
  }
  $n = @(& $ADB devices | Select-Object -Skip 1 | Where-Object { $_ -match "`tdevice$" }).Count
  if ($n -lt 1) { Die "No device in 'device' state. Enable USB debugging and authorize the PC." }
  if ($n -gt 1) { Die "Multiple devices. Set ANDROID_SERIAL to pick one." }
}

function Has-Device {
  if (-not (Get-Command $ADB -ErrorAction SilentlyContinue)) { return $false }
  try { $n = @(& $ADB devices | Select-Object -Skip 1 | Where-Object { $_ -match "`tdevice$" }).Count }
  catch { return $false }
  return ($n -ge 1)
}

function Pkgs-For ($cat) {
  switch ($cat) {
    'google' { $GOOGLE }
    'oem'    { $OEM }
    'social' { $SOCIAL }
    'all'    { $GOOGLE + $OEM + $SOCIAL }
    default  { Die "Unknown category '$cat'. Use: google oem social all" }
  }
}

function Installed-User0 {
  (& $ADB shell pm list packages --user 0 2>$null) -replace '^package:','' -replace "`r",'' |
    Where-Object { $_ -ne '' }
}

# --- commands --------------------------------------------------------------
function Cmd-Check {
  Banner; Need-Adb
  Head "Device connected"
  OK ("vendor:  " + ((& $ADB shell getprop ro.product.manufacturer) -replace "`r",''))
  OK ("model:   " + ((& $ADB shell getprop ro.product.model) -replace "`r",''))
  OK ("android: " + ((& $ADB shell getprop ro.build.version.release) -replace "`r",''))
  OK ("DNS mode: " + ((& $ADB shell settings get global private_dns_mode) -replace "`r",''))
}

function Cmd-Backup {
  Need-Adb
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $f = Join-Path $BackupDir "packages-$stamp.txt"
  Installed-User0 | Sort-Object | Set-Content -Encoding ASCII $f
  Copy-Item $f (Join-Path $BackupDir 'packages-latest.txt') -Force
  OK ("Saved " + (Get-Content $f).Count + " packages to $f")
  Write-Host "  keep this file — your restore reference" -ForegroundColor DarkGray
}

function Cmd-List ($cat='all') {
  Need-Adb
  $present = Installed-User0
  Head "Removable in '$cat' (present on THIS device)"
  $found = 0
  foreach ($p in (Pkgs-For $cat)) {
    if ($present -contains $p) { Write-Host "  . $p" -ForegroundColor Yellow; $found++ }
  }
  Write-Host ("  total: $found") -ForegroundColor White
}

function Cmd-Debloat ($cat='all') {
  Need-Adb
  Cmd-Backup | Out-Null
  Warn "About to disable these for user 0 (reversible, APK kept):"
  Cmd-List $cat
  Write-Host ""
  $ans = Read-Host "Proceed? type yes"
  if ($ans -ne 'yes') { Warn "Aborted."; return }
  $present = Installed-User0
  $done = 0; $skip = 0
  Head "Removing"
  foreach ($p in (Pkgs-For $cat)) {
    if ($present -notcontains $p) { $skip++; continue }
    $r = & $ADB shell pm uninstall -k --user 0 $p 2>$null
    if ($r -match 'Success') { OK $p; $done++ } else { Bad "$p (protected/absent)"; $skip++ }
  }
  Write-Host ""
  Write-Host ("removed $done . skipped $skip . reboot recommended") -ForegroundColor Green
}

function Cmd-Dns ($dnsHost='dns.adguard.com') {
  Need-Adb
  & $ADB shell settings put global private_dns_mode hostname | Out-Null
  & $ADB shell settings put global private_dns_specifier $dnsHost | Out-Null
  OK "Private DNS (DoT) set to: $dnsHost"
}

function Cmd-DnsOff {
  Need-Adb
  & $ADB shell settings put global private_dns_mode off | Out-Null
  Write-Host "Private DNS turned OFF."
}

function Cmd-Restore ($pkg) {
  Need-Adb
  if (-not $pkg) { Die "Usage: restore <package>" }
  & $ADB shell cmd package install-existing $pkg | Out-Null
  Write-Host "Re-enabled $pkg"
}

function Cmd-RestoreAll {
  Need-Adb
  $f = Join-Path $BackupDir 'packages-latest.txt'
  if (-not (Test-Path $f)) { Die "No backup at $f. Run backup before debloating next time." }
  $now = Installed-User0
  $n = 0
  foreach ($p in (Get-Content $f)) {
    if ($p -and ($now -notcontains $p)) {
      & $ADB shell cmd package install-existing $p 2>$null | Out-Null
      Write-Host "restored $p"; $n++
    }
  }
  Write-Host "Restored $n packages from backup."
}

function Cmd-Perms ($pkg) {
  Need-Adb
  if (-not $pkg) { Die "Usage: perms <package>" }
  $dump = & $ADB shell dumpsys package $pkg
  $show = $false
  foreach ($line in $dump) {
    if ($line -match 'requested permissions:') { $show = $true }
    if ($line -match 'install permissions:')   { break }
    if ($show) { Write-Host $line }
  }
}

function Cmd-Harden ($pkg) {
  Need-Adb
  if (-not $pkg) { Die "Usage: harden <package>" }
  Write-Host "Revoking sensitive permissions from $pkg ..."
  foreach ($perm in $HardPerms) {
    & $ADB shell pm revoke $pkg $perm 2>$null | Out-Null
    Write-Host "  revoked $perm"
  }
  foreach ($op in 'COARSE_LOCATION','FINE_LOCATION','CAMERA','RECORD_AUDIO','READ_CLIPBOARD','READ_CONTACTS','GET_USAGE_STATS','BODY_SENSORS') {
    & $ADB shell appops set $pkg $op deny 2>$null | Out-Null
  }
  Write-Host "Done. $pkg can no longer reach location/mic/camera/contacts/clipboard."
}

function Cmd-RestrictBg ($pkg) {
  Need-Adb
  if (-not $pkg) { Die "Usage: restrict-bg <package>" }
  & $ADB shell appops set $pkg RUN_IN_BACKGROUND deny 2>$null | Out-Null
  & $ADB shell appops set $pkg RUN_ANY_IN_BACKGROUND deny 2>$null | Out-Null
  Write-Host "Background run denied for $pkg."
}

function Cmd-SensorsOff ($pkg) {
  Need-Adb
  if (-not $pkg) { Die "Usage: sensors-off <package>" }
  foreach ($op in 'BODY_SENSORS','READ_CLIPBOARD','WRITE_CLIPBOARD','GET_USAGE_STATS','SYSTEM_ALERT_WINDOW','BOOT_COMPLETED','VIBRATE') {
    & $ADB shell appops set $pkg $op deny 2>$null | Out-Null
  }
  Write-Host "Sensors/clipboard/overlay/autostart denied for $pkg."
}

function Cmd-TelemetryOff {
  Need-Adb
  Write-Host "Disabling OS-level usage & crash reporting ..."
  & $ADB shell settings put secure send_action_app_error 0 2>$null | Out-Null
  & $ADB shell settings put global assisted_gps_enabled 0 2>$null | Out-Null
  & $ADB shell appops set com.google.android.gms GET_USAGE_STATS deny 2>$null | Out-Null
  Write-Host "Done. Reset the Advertising ID in Settings > Privacy > Ads (not possible via ADB)."
}

function Cmd-SandboxInfo {
@"
SANDBOXING WITHOUT ROOT — three real options
=============================================
1) WORK PROFILE via Shelter (F-Droid) or Island — a separate container;
   apps inside cannot see your main contacts/files/accounts. Freeze them so
   they never run in the background.
2) PRIVATE SPACE (Android 15+, built in) — Settings > Security & privacy >
   Private Space. Hidden, separately-encrypted profile with its own Play Store.
3) RethinkDNS — on-device firewall + DNS, per-app internet block, no root.

Recommended: debloat + harden + Private DNS (or RethinkDNS) + a work profile
for every snoopy social app. Google keeps working throughout.
"@ | Write-Host
}

function Cmd-InstallDialer ($apk) {
  Need-Adb
  if (-not $apk) {
    $cands = @('.\SecureDialer-debug.apk')
    if ($PSScriptRoot) { $cands = @((Join-Path $PSScriptRoot 'SecureDialer-debug.apk')) + $cands }
    foreach ($c in $cands) { if (Test-Path $c) { $apk = $c; break } }
  }
  # Not found locally? Download the published build.
  if (-not $apk -or -not (Test-Path $apk)) {
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) 'SecureDialer-debug.apk'
    Head "Downloading Secure Dialer"
    OK "from: $DialerApkUrl"
    try { Invoke-WebRequest -UseBasicParsing -Uri $DialerApkUrl -OutFile $tmp }
    catch { Die "Download failed. Pass a local path: install-dialer <apk>" }
    $apk = $tmp
  }
  if (-not (Test-Path $apk)) { Die "APK not found. Usage: install-dialer <path>" }
  Head "Installing Secure Dialer"
  OK "apk: $apk"
  $r = & $ADB install -r -g -d $apk 2>&1
  if ($r -notmatch 'Success') { $r = & $ADB install -r -d $apk 2>&1 }
  if ($r -match 'Success') { OK "installed $DialerPkg" }
  else { Die "Install failed. Enable 'Install via USB' in Developer options and retry." }
  Write-Host ""
  Warn "Make it your default phone app to enable call recording:"
  Write-Host "  Settings > Apps > Default apps > Phone app > Secure Dialer" -ForegroundColor DarkGray
  Write-Host "  Two-way recording needs a privileged source (custom ROM). On stock it records your mic only." -ForegroundColor DarkGray
}

function Cmd-InstallApp ($key) {
  Need-Adb
  if (-not $key) { Die "Usage: install-app <name>" }
  $a = $Apps | Where-Object { $_.key -eq $key } | Select-Object -First 1
  if (-not $a) { Die "Unknown app '$key'. Run 'apps' for the list." }

  Head "Installing $($a.name)"
  OK $a.desc
  OK "source: $(Spec-Label $a.spec)"

  Write-Host "  resolving latest APK..."
  $url = Resolve-ApkUrl $a.spec
  if (-not $url) { Die "Couldn't find a download URL for $($a.name) (source may have changed, or GitHub rate-limited you — try again later)." }
  OK "found: $url"

  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) "droidnator-$($a.pkg).apk"
  try { Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmp }
  catch { Die "Download failed for $($a.name)." }

  Write-Host "  installing on the device..."
  & $ADB install -r -g $tmp 2>$null | Out-Null
  if ($LASTEXITCODE -eq 0) {
    OK "$($a.name) installed"
  } else {
    & $ADB install -r $tmp 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) {
      OK "$($a.name) installed (grant its permissions in Settings)"
    } else {
      Bad "adb install failed"
      Write-Host "  the APK is here, try manually: $tmp" -ForegroundColor DarkGray
      Remove-Item -Force $tmp -ErrorAction SilentlyContinue
      return
    }
  }
  Remove-Item -Force $tmp -ErrorAction SilentlyContinue
}

# --- menus -----------------------------------------------------------------
# --- language / език -------------------------------------------------------
$script:Lang = if ($env:DN_LANG) { $env:DN_LANG } else { 'en' }

$script:Strings = @{
  en = @{
    m_check='Check device'; m_backup='Backup package list'; m_debloat='Debloat  (remove bloat)';
    m_dns='Private DNS'; m_harden='Harden an app'; m_telemetry='Telemetry OFF (OS-wide)';
    m_apps='Privacy apps (install)'; m_dialer='Install Secure Dialer'; m_sandbox='Sandbox guide';
    m_restore='Restore / undo'; m_exit='Exit'; select='select'; back='Back';
    enter_cont='press Enter to continue'; bye='bye.';
    nodev='no device — connect USB, enable USB debugging, authorize';
    db_title='Debloat (reversible . keeps Google working)'; db_list='List what would be removed (all)';
    db_google='Remove Google extras (Maps/YT/Photos...)'; db_oem='Remove OEM bloat (Samsung/Xiaomi/...)';
    db_social='Remove social (FB/IG/TikTok...)'; db_all='Remove EVERYTHING above';
    dns_title='Private DNS (DoT, encrypted)'; dns_custom='Custom hostname...'; dns_off='Turn OFF (automatic)';
    dns_hostname='hostname'; h_pkg_prompt='package name (e.g. com.facebook.katana)'; h_title='Harden';
    h_revoke='Revoke location/cam/mic/contacts/SMS...'; h_bg='Block background run'; h_sensors='Deny sensors/clipboard/overlay/autostart';
    h_perms='Show its granted permissions'; apps_title='Privacy apps — downloads & installs the latest APK via ADB';
    r_title='Restore (undo debloat)'; r_one='Restore ONE package by name'; r_all='Restore EVERYTHING from last backup';
    r_pkg_prompt='package'
  }
  bg = @{
    m_check='Провери устройството'; m_backup='Архивирай списъка с пакети'; m_debloat='Разчистване (премахни bloat)';
    m_dns='Частен DNS'; m_harden='Заключи приложение'; m_telemetry='Телеметрия ИЗКЛ. (цялата система)';
    m_apps='Privacy приложения (инсталирай)'; m_dialer='Инсталирай Secure Dialer'; m_sandbox='Sandbox ръководство';
    m_restore='Възстанови / върни'; m_exit='Изход'; select='избери'; back='Назад';
    enter_cont='натисни Enter за да продължиш'; bye='чао.';
    nodev='няма устройство — свържи USB, включи USB debugging, разреши';
    db_title='Разчистване (обратимо . Google остава работещ)'; db_list='Покажи какво би се премахнало (всичко)';
    db_google='Премахни Google добавки (Maps/YT/Photos...)'; db_oem='Премахни OEM bloat (Samsung/Xiaomi/...)';
    db_social='Премахни социални (FB/IG/TikTok...)'; db_all='Премахни ВСИЧКО по-горе';
    dns_title='Частен DNS (DoT, криптиран)'; dns_custom='Собствен адрес...'; dns_off='Изключи (автоматично)';
    dns_hostname='адрес'; h_pkg_prompt='име на пакет (напр. com.facebook.katana)'; h_title='Заключване на';
    h_revoke='Отнеми локация/камера/микрофон/контакти/SMS...'; h_bg='Спри фонова работа'; h_sensors='Откажи сензори/клипборд/overlay/автостарт';
    h_perms='Покажи дадените разрешения'; apps_title='Privacy приложения — тегли и инсталира най-новия APK през ADB';
    r_title='Възстановяване (върни debloat)'; r_one='Възстанови ЕДИН пакет по име'; r_all='Възстанови ВСИЧКО от последния backup';
    r_pkg_prompt='пакет'
  }
}

function T ($k) {
  $tbl = $script:Strings[$script:Lang]
  if ($tbl -and $tbl.ContainsKey($k)) { return $tbl[$k] }
  return $k
}

function Pick-Language {
  Clear-Host
  Banner
  Write-Host ""
  Write-Host "  Select language / Избери език:"
  Write-Host "    1  " -ForegroundColor Cyan -NoNewline; Write-Host "English (default)"
  Write-Host "    2  " -ForegroundColor Cyan -NoNewline; Write-Host "Български"
  $c = Read-Host "`n  >"
  if ($c -eq '2' -or $c -eq 'bg' -or $c -eq 'BG') { $script:Lang = 'bg' } else { $script:Lang = 'en' }
}

function Pause-Key { Write-Host ""; Read-Host (T 'enter_cont') | Out-Null }

function Device-Line {
  if (Has-Device) {
    $v = (& $ADB shell getprop ro.product.manufacturer) -replace "`r",''
    $m = (& $ADB shell getprop ro.product.model) -replace "`r",''
    $o = (& $ADB shell getprop ro.build.version.release) -replace "`r",''
    $d = (& $ADB shell settings get global private_dns_mode) -replace "`r",''
    Write-Host "  * " -ForegroundColor Green -NoNewline
    Write-Host "$v $m . Android $o . DNS: $d"
  } else {
    Write-Host "  * " -ForegroundColor Red -NoNewline
    Write-Host (T 'nodev')
  }
}

function MItem ($k,$t){ Write-Host "  $k  " -ForegroundColor Cyan -NoNewline; Write-Host $t }

function Menu-Debloat {
  while ($true) {
    Head (T 'db_title')
    MItem 1 (T 'db_list')
    MItem 2 (T 'db_google')
    MItem 3 (T 'db_oem')
    MItem 4 (T 'db_social')
    MItem 5 (T 'db_all')
    MItem 0 (T 'back')
    switch (Read-Host "`n$(T 'select')") {
      '1' { Cmd-List all; Pause-Key }
      '2' { Cmd-Debloat google; Pause-Key }
      '3' { Cmd-Debloat oem; Pause-Key }
      '4' { Cmd-Debloat social; Pause-Key }
      '5' { Cmd-Debloat all; Pause-Key }
      '0' { return }
      ''  { return }
      default { Warn "?" }
    }
  }
}

function Menu-Dns {
  while ($true) {
    Head (T 'dns_title')
    MItem 1 "AdGuard    (dns.adguard.com)"
    MItem 2 "Cloudflare (one.one.one.one)"
    MItem 3 "Quad9      (dns.quad9.net)"
    MItem 4 (T 'dns_custom')
    MItem 5 (T 'dns_off')
    MItem 0 (T 'back')
    switch (Read-Host "`n$(T 'select')") {
      '1' { Cmd-Dns 'dns.adguard.com'; Pause-Key }
      '2' { Cmd-Dns 'one.one.one.one'; Pause-Key }
      '3' { Cmd-Dns 'dns.quad9.net'; Pause-Key }
      '4' { $h = Read-Host (T 'dns_hostname'); if ($h) { Cmd-Dns $h }; Pause-Key }
      '5' { Cmd-DnsOff; Pause-Key }
      '0' { return }; '' { return }
      default { Warn "?" }
    }
  }
}

function Menu-Harden {
  $p = Read-Host (T 'h_pkg_prompt')
  if (-not $p) { return }
  while ($true) {
    Head ("{0} {1}" -f (T 'h_title'), $p)
    MItem 1 (T 'h_revoke')
    MItem 2 (T 'h_bg')
    MItem 3 (T 'h_sensors')
    MItem 4 (T 'h_perms')
    MItem 0 (T 'back')
    switch (Read-Host "`n$(T 'select')") {
      '1' { Cmd-Harden $p; Pause-Key }
      '2' { Cmd-RestrictBg $p; Pause-Key }
      '3' { Cmd-SensorsOff $p; Pause-Key }
      '4' { Cmd-Perms $p; Pause-Key }
      '0' { return }; '' { return }
      default { Warn "?" }
    }
  }
}

function Menu-Apps {
  while ($true) {
    Head (T 'apps_title')
    for ($i=0; $i -lt $Apps.Count; $i++) {
      $a = $Apps[$i]
      Write-Host ("  {0}  " -f ($i+1)) -ForegroundColor Cyan -NoNewline
      Write-Host ("{0,-13} " -f $a.name) -NoNewline
      Write-Host ("{0} ({1})" -f $a.desc, (Spec-Label $a.spec)) -ForegroundColor DarkGray
    }
    MItem 0 (T 'back')
    $sel = Read-Host "`n$(T 'select')"
    if ($sel -eq '0' -or $sel -eq '') { return }
    if ($sel -match '^\d+$' -and [int]$sel -ge 1 -and [int]$sel -le $Apps.Count) {
      Cmd-InstallApp $Apps[[int]$sel-1].key; Pause-Key
    } else { Warn "?" }
  }
}

function Menu-Restore {
  while ($true) {
    Head (T 'r_title')
    MItem 1 (T 'r_one')
    MItem 2 (T 'r_all')
    MItem 0 (T 'back')
    switch (Read-Host "`n$(T 'select')") {
      '1' { $p = Read-Host (T 'r_pkg_prompt'); if ($p) { Cmd-Restore $p }; Pause-Key }
      '2' { Cmd-RestoreAll; Pause-Key }
      '0' { return }; '' { return }
      default { Warn "?" }
    }
  }
}

function Menu-Main {
  Pick-Language
  while ($true) {
    Clear-Host
    Banner
    Device-Line
    Write-Host ""
    MItem 1 (T 'm_check')
    MItem 2 (T 'm_backup')
    MItem 3 (T 'm_debloat')
    MItem 4 (T 'm_dns')
    MItem 5 (T 'm_harden')
    MItem 6 (T 'm_telemetry')
    MItem 7 (T 'm_apps')
    MItem 8 (T 'm_dialer')
    MItem 9 (T 'm_sandbox')
    MItem 'r' (T 'm_restore')
    MItem 0 (T 'm_exit')
    switch (Read-Host "`n$(T 'select')") {
      '1' { Cmd-Check; Pause-Key }
      '2' { Cmd-Backup; Pause-Key }
      '3' { Menu-Debloat }
      '4' { Menu-Dns }
      '5' { Menu-Harden }
      '6' { Cmd-TelemetryOff; Pause-Key }
      '7' { Menu-Apps }
      '8' { Cmd-InstallDialer; Pause-Key }
      '9' { Cmd-SandboxInfo; Pause-Key }
      'r' { Menu-Restore }; 'R' { Menu-Restore }
      'l' { Pick-Language }; 'L' { Pick-Language }
      '0' { Write-Host ("`n  " + (T 'bye')); return }
      'q' { return }; 'Q' { return }
      '' { }
      default { Warn "?"; Start-Sleep 1 }
    }
  }
}

# --- dispatch --------------------------------------------------------------
$cmd = if ($args.Count -ge 1) { $args[0] } else { '' }
$rest = if ($args.Count -ge 2) { $args[1..($args.Count-1)] } else { @() }

switch ($cmd) {
  'check'         { Cmd-Check }
  'backup'        { Cmd-Backup }
  'list'          { Cmd-List ($rest[0]) }
  'debloat'       { Cmd-Debloat ($rest[0]) }
  'dns'           { Cmd-Dns ($rest[0]) }
  'dns-off'       { Cmd-DnsOff }
  'restore'       { Cmd-Restore ($rest[0]) }
  'restore-all'   { Cmd-RestoreAll }
  'harden'        { Cmd-Harden ($rest[0]) }
  'restrict-bg'   { Cmd-RestrictBg ($rest[0]) }
  'sensors-off'   { Cmd-SensorsOff ($rest[0]) }
  'perms'         { Cmd-Perms ($rest[0]) }
  'telemetry-off' { Cmd-TelemetryOff }
  'sandbox-info'  { Cmd-SandboxInfo }
  'install-dialer'{ Cmd-InstallDialer ($rest[0]) }
  'install-app'   { Cmd-InstallApp ($rest[0]) }
  'menu'          { Menu-Main }
  ''              { Menu-Main }
  default         { Warn "Unknown command '$cmd'. Run with no arguments for the menu." }
}
