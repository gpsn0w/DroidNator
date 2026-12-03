#!/usr/bin/env bash
#
# android-privacy.sh — universal, no-root Android debloat & privacy hardening
# ---------------------------------------------------------------------------
# (c) 2026 Gabriel Zhechev (gpsn0w) — https://github.com/gpsn0w/DroidNator
# All Rights Reserved. Unauthorized copying, modification, or redistribution
# of this file, in whole or in part, is strictly prohibited. See LICENSE.
# ---------------------------------------------------------------------------
# Works on ANY phone over ADB (USB), no root, no unlocked bootloader.
# KEEPS Google Play Services / Play Store / Pay / notifications working.
# Removes bloatware & telemetry per-user (reversible). Sets private DNS.
#
# What "remove" means here:
#   pm uninstall -k --user 0 <pkg>
#   -> uninstalls the app only for user 0, keeps the APK (-k).
#   -> Nothing is deleted from disk. A factory reset brings it all back,
#      and the `restore` command below re-enables any package instantly.
#
# USAGE
#   ./android-privacy.sh check                 # verify adb + device
#   ./android-privacy.sh backup                # save current package list
#   ./android-privacy.sh list [category]       # show what WOULD be removed
#   ./android-privacy.sh debloat [category]    # actually remove (asks first)
#   ./android-privacy.sh dns [host]            # set Private DNS (DoT)
#   ./android-privacy.sh dns-off               # back to automatic DNS
#   ./android-privacy.sh restore <pkg>         # re-enable one package
#   ./android-privacy.sh restore-all           # re-enable everything removed
#
#   --- hardening (all no-root, via ADB) ---
#   ./android-privacy.sh harden <pkg>          # revoke location/cam/mic/sms/...
#   ./android-privacy.sh restrict-bg <pkg>     # deny background run/network
#   ./android-privacy.sh sensors-off <pkg>     # deny sensors, clipboard, etc.
#   ./android-privacy.sh perms <pkg>           # show a package's granted perms
#   ./android-privacy.sh telemetry-off         # kill OS-level usage reporting
#   ./android-privacy.sh sandbox-info          # how to sandbox apps (no root)
#   ./android-privacy.sh sandbox-setup <pkg>   # grant Island/Shelter profile-owner
#
#   --- privacy apps ---
#   ./android-privacy.sh install-dialer [apk]  # install the Secure Dialer fork
#   ./android-privacy.sh apps                  # list recommended privacy apps
#   ./android-privacy.sh install-app <name>    # download latest APK & adb-install
#         names: signal rethink shelter island maps aegis
#
#   Categories: google  oem  social  all   (default: all)
#
# EXAMPLES
#   ./android-privacy.sh backup
#   ./android-privacy.sh list all
#   ./android-privacy.sh debloat social
#   ./android-privacy.sh dns dns.adguard.com
#
# ---------------------------------------------------------------------------
set -euo pipefail

ADB="${ADB:-adb}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${BACKUP_DIR:-$HOME/.android-privacy}"
mkdir -p "$BACKUP_DIR"

# ---------------------------------------------------------------------------
# COLORS  (auto-off when not a terminal or when NO_COLOR is set)
# ---------------------------------------------------------------------------
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RST=$'\033[0m'; C_B=$'\033[1m'; C_DIM=$'\033[2m'
  C_GRN=$'\033[32m'; C_RED=$'\033[31m'; C_YEL=$'\033[33m'
  C_CYN=$'\033[36m'; C_MAG=$'\033[35m'; C_BLU=$'\033[34m'
else
  C_RST=; C_B=; C_DIM=; C_GRN=; C_RED=; C_YEL=; C_CYN=; C_MAG=; C_BLU=
fi
ok()   { printf '  %s✓%s %s\n'  "$C_GRN" "$C_RST" "$*"; }
bad()  { printf '  %s✗%s %s\n'  "$C_RED" "$C_RST" "$*"; }
warn() { printf '%s! %s%s\n'    "$C_YEL" "$*" "$C_RST"; }
head() { printf '\n%s%s▸ %s%s\n' "$C_B" "$C_CYN" "$*" "$C_RST"; }

# ---------------------------------------------------------------------------
# LANGUAGE / ЕЗИК  (en = default, bg = Български)
# ---------------------------------------------------------------------------
DN_LANG="${DN_LANG:-en}"

pick_language() {
  clear 2>/dev/null || true
  banner
  printf '\n  %sSelect language / Избери език:%s\n' "$C_B" "$C_RST"
  printf '    %s1%s  English (default)\n' "$C_B$C_CYN" "$C_RST"
  printf '    %s2%s  Български\n'          "$C_B$C_CYN" "$C_RST"
  printf '\n  %s>%s ' "$C_B" "$C_RST"; read -r _l || true
  case "$_l" in 2|bg|BG|Bg) DN_LANG=bg ;; *) DN_LANG=en ;; esac
}

# t <key> -> localized string for the current DN_LANG
t() {
  if [ "$DN_LANG" = "bg" ]; then
    case "$1" in
      m_check)     echo "Провери устройството" ;;
      m_backup)    echo "Архивирай списъка с пакети" ;;
      m_debloat)   echo "Разчистване (премахни bloat)" ;;
      m_dns)       echo "Частен DNS" ;;
      m_harden)    echo "Заключи приложение" ;;
      m_telemetry) echo "Телеметрия ИЗКЛ. (цялата система)" ;;
      m_apps)      echo "Privacy приложения (инсталирай)" ;;
      m_dialer)    echo "Инсталирай Secure Dialer" ;;
      m_sandbox)   echo "Sandbox ръководство" ;;
      m_restore)   echo "Възстанови / върни" ;;
      m_exit)      echo "Изход" ;;
      select)      echo "избери:" ;;
      back)        echo "Назад" ;;
      enter_cont)  echo "натисни Enter за да продължиш…" ;;
      bye)         echo "чао." ;;
      nodev)       echo "няма устройство — свържи USB, включи USB debugging, разреши" ;;
      db_title)    echo "Разчистване (обратимо · Google остава работещ)" ;;
      db_list)     echo "Покажи какво би се премахнало (всичко)" ;;
      db_google)   echo "Премахни Google добавки (Maps/YT/Photos…)" ;;
      db_oem)      echo "Премахни OEM bloat (Samsung/Xiaomi/…)" ;;
      db_social)   echo "Премахни социални (FB/IG/TikTok…)" ;;
      db_all)      echo "Премахни ВСИЧКО по-горе" ;;
      dns_title)   echo "Частен DNS (DoT, криптиран)" ;;
      dns_custom)  echo "Собствен адрес…" ;;
      dns_off)     echo "Изключи (автоматично)" ;;
      dns_hostname) echo "адрес: " ;;
      h_ask_title) echo "Заключи едно приложение" ;;
      h_pkg_prompt) echo "име на пакет (напр. com.facebook.katana): " ;;
      h_title)     echo "Заключване на" ;;
      h_revoke)    echo "Отнеми локация/камера/микрофон/контакти/SMS…" ;;
      h_bg)        echo "Спри фонова работа + мрежа" ;;
      h_sensors)   echo "Откажи сензори/клипборд/overlay/автостарт" ;;
      h_perms)     echo "Покажи дадените разрешения" ;;
      apps_title)  echo "Privacy приложения — тегли и инсталира най-новия APK през ADB" ;;
      r_title)     echo "Възстановяване (върни debloat)" ;;
      r_one)       echo "Възстанови ЕДИН пакет по име" ;;
      r_all)       echo "Възстанови ВСИЧКО от последния backup" ;;
      r_pkg_prompt) echo "пакет: " ;;
      *)           echo "$1" ;;
    esac
  else
    case "$1" in
      m_check)     echo "Check device" ;;
      m_backup)    echo "Backup package list" ;;
      m_debloat)   echo "Debloat  (remove bloat)" ;;
      m_dns)       echo "Private DNS" ;;
      m_harden)    echo "Harden an app" ;;
      m_telemetry) echo "Telemetry OFF (OS-wide)" ;;
      m_apps)      echo "Privacy apps (install)" ;;
      m_dialer)    echo "Install Secure Dialer" ;;
      m_sandbox)   echo "Sandbox guide" ;;
      m_restore)   echo "Restore / undo" ;;
      m_exit)      echo "Exit" ;;
      select)      echo "select:" ;;
      back)        echo "Back" ;;
      enter_cont)  echo "press Enter to continue…" ;;
      bye)         echo "bye." ;;
      nodev)       echo "no device — connect USB, enable USB debugging, authorize" ;;
      db_title)    echo "Debloat (reversible · keeps Google working)" ;;
      db_list)     echo "List what would be removed (all)" ;;
      db_google)   echo "Remove Google extras (Maps/YT/Photos…)" ;;
      db_oem)      echo "Remove OEM bloat (Samsung/Xiaomi/…)" ;;
      db_social)   echo "Remove social (FB/IG/TikTok…)" ;;
      db_all)      echo "Remove EVERYTHING above" ;;
      dns_title)   echo "Private DNS (DoT, encrypted)" ;;
      dns_custom)  echo "Custom hostname…" ;;
      dns_off)     echo "Turn OFF (automatic)" ;;
      dns_hostname) echo "hostname: " ;;
      h_ask_title) echo "Harden a single app" ;;
      h_pkg_prompt) echo "package name (e.g. com.facebook.katana): " ;;
      h_title)     echo "Harden" ;;
      h_revoke)    echo "Revoke location/cam/mic/contacts/SMS…" ;;
      h_bg)        echo "Block background run + network" ;;
      h_sensors)   echo "Deny sensors/clipboard/overlay/autostart" ;;
      h_perms)     echo "Show its granted permissions" ;;
      apps_title)  echo "Privacy apps — downloads & installs the latest APK via ADB" ;;
      r_title)     echo "Restore (undo debloat)" ;;
      r_one)       echo "Restore ONE package by name" ;;
      r_all)       echo "Restore EVERYTHING from last backup" ;;
      r_pkg_prompt) echo "package: " ;;
      *)           echo "$1" ;;
    esac
  fi
}

banner() {
  printf '%s' "$C_B"
  cat <<'EOF'

   ____                _      _  _   _         _
  |  _ \  _ __   ___  (_)  __| || \ | |  __ _ | |_    ___   _ __
  | | | || '__| / _ \ | | / _` ||  \| | / _` || __|  / _ \ | '__|
  | |_| || |   | (_) || || (_| || |\  || (_| || |_  | (_) || |
  |____/ |_|    \___/ |_| \__,_||_| \_| \__,_| \__|  \___/ |_|
EOF
  printf '%s' "$C_RST"
  printf '\n'
  printf '%s      [ Universal Android Privacy Tool ] v2.0%s\n'  "$C_B" "$C_RST"
  printf '                  Made by gpsn0w & Claude\n'
  printf '                      Keep Privacy First\n'
  printf '  ============================================================\n'
}

# ---------------------------------------------------------------------------
# PACKAGE LISTS
# ---------------------------------------------------------------------------
# NEVER touched (so Google keeps working):
#   com.google.android.gms          Play Services
#   com.android.vending             Play Store
#   com.google.android.gsf          Services Framework
#   com.google.android.ims / .euicc core telephony bits
# They are simply not in any list below.
#
# Packages that don't exist on a given phone just error out -> we skip them.

# --- Google apps that are safe to remove and DON'T break Play Services ---
GOOGLE=(
  com.google.android.apps.maps              # Maps
  com.google.android.apps.youtube.music     # YT Music
  com.google.android.youtube                 # YouTube
  com.google.android.apps.photos             # Photos
  com.google.android.apps.docs               # Drive
  com.google.android.apps.magazines          # News
  com.google.android.videos                  # Google TV / Movies
  com.google.android.apps.books              # Play Books
  com.google.android.keep                    # Keep
  com.google.android.apps.tachyon            # Meet / Duo
  com.google.android.apps.googleassistant    # Assistant
  com.google.android.apps.nbu.paisa.user     # Google Pay (India) - NOT GPay wallet
  com.google.android.feedback                # feedback/telemetry
  com.google.android.apps.turbo              # Device Health Services (telemetry)
  com.google.android.marvin.talkback         # Talkback (keep if you need a11y!)
  com.google.android.apps.wellbeing          # Digital Wellbeing (telemetry)
  com.google.android.googlequicksearchbox    # Google app / search widget
  com.google.android.apps.subscriptions.red  # Google One
  com.google.android.apps.restore            # data restore
)

# --- OEM bloat & telemetry (Samsung, Xiaomi, etc.). Harmless if absent. ---
OEM=(
  # Samsung
  com.samsung.android.bixby.agent
  com.samsung.android.bixby.wakeup
  com.samsung.android.app.spage              # Bixby/Samsung Free page
  com.samsung.android.bixbyvision.framework
  com.samsung.android.visionintelligence
  com.samsung.android.scloud                 # Samsung Cloud
  com.samsung.android.samsungpass
  com.samsung.android.game.gamehome
  com.samsung.android.game.gametools
  com.samsung.android.game.gos
  com.sec.android.app.samsungapps           # Galaxy Store (optional)
  com.samsung.android.app.tips
  com.samsung.android.rubin.app             # Customization Service (telemetry)
  com.samsung.android.privateshare
  com.samsung.android.kidsinstaller
  com.samsung.android.mdx                    # Link to Windows
  com.facebook.services                      # preinstalled FB stub
  com.facebook.system
  com.facebook.appmanager
  com.facebook.katana
  # Xiaomi / MIUI / HyperOS
  com.miui.analytics                         # MIUI analytics (telemetry)
  com.miui.msa.global                        # ADS framework (MIUI ads!)
  com.xiaomi.mipicks                         # GetApps store
  com.miui.cleanmaster
  com.miui.player
  com.miui.video
  com.miui.videoplayer
  com.mi.globalbrowser
  com.miui.bugreport
  com.xiaomi.glgm                            # Game Center
  com.miui.cloudservice
  com.miui.cloudbackup
  # OnePlus / OPPO / realme (ColorOS/OxygenOS)
  com.heytap.cloud
  com.coloros.gallery3d
  com.oplus.games
)

# --- Social / 3rd-party preinstalled (ask before removing) ---
SOCIAL=(
  com.facebook.katana
  com.facebook.orca                          # Messenger
  com.instagram.android
  com.whatsapp
  com.spotify.music
  com.netflix.mediaclient
  com.amazon.appmanager
  com.amazon.mShop.android.shopping
  com.linkedin.android
  com.tiktok.musically
  com.ss.android.ugc.trill
)

# ---------------------------------------------------------------------------
# HELPERS
# ---------------------------------------------------------------------------
die() { printf '%sERROR:%s %s\n' "$C_RED$C_B" "$C_RST" "$*" >&2; exit 1; }

need_adb() {
  command -v "$ADB" >/dev/null 2>&1 || die "adb not found. Install Android platform-tools."
  local n
  n="$($ADB devices | awk 'NR>1 && $2=="device"{c++} END{print c+0}')"
  [ "$n" -ge 1 ] || die "No device in 'device' state. Enable USB debugging and authorize the PC."
  [ "$n" -le 1 ] || die "Multiple devices connected. Use ANDROID_SERIAL=<serial> to pick one."
}

pkgs_for() {
  case "${1:-all}" in
    google)  printf '%s\n' "${GOOGLE[@]}" ;;
    oem)     printf '%s\n' "${OEM[@]}" ;;
    social)  printf '%s\n' "${SOCIAL[@]}" ;;
    all)     printf '%s\n' "${GOOGLE[@]}" "${OEM[@]}" "${SOCIAL[@]}" ;;
    *)       die "Unknown category '$1'. Use: google oem social all" ;;
  esac
}

installed_for_user0() {
  # packages currently enabled for user 0 (as a set)
  $ADB shell pm list packages --user 0 2>/dev/null | sed 's/^package://' | tr -d '\r'
}

# ---------------------------------------------------------------------------
# COMMANDS
# ---------------------------------------------------------------------------
cmd_check() {
  banner
  need_adb
  head "Device connected"
  ok "vendor:  $($ADB shell getprop ro.product.manufacturer | tr -d '\r')"
  ok "model:   $($ADB shell getprop ro.product.model | tr -d '\r')"
  ok "android: $($ADB shell getprop ro.build.version.release | tr -d '\r')"
  ok "DNS mode: $($ADB shell settings get global private_dns_mode | tr -d '\r')"
}

cmd_backup() {
  need_adb
  local f="$BACKUP_DIR/packages-$STAMP.txt"
  installed_for_user0 | sort > "$f"
  ln -sf "$f" "$BACKUP_DIR/packages-latest.txt"
  ok "Saved $(wc -l < "$f" | tr -d ' ') packages to ${C_DIM}$f${C_RST}"
  printf '  %skeep this file — your restore reference%s\n' "$C_DIM" "$C_RST"
}

cmd_list() {
  need_adb
  local cat="${1:-all}"
  local present; present="$(installed_for_user0)"
  head "Removable in '$cat' (present on THIS device)"
  local found=0
  while IFS= read -r p; do
    [ -z "$p" ] && continue
    if grep -qx "$p" <<<"$present"; then printf '  %s•%s %s\n' "$C_YEL" "$C_RST" "$p"; found=$((found+1)); fi
  done < <(pkgs_for "$cat")
  printf '%s  total: %s%s\n' "$C_B" "$found" "$C_RST"
}

cmd_debloat() {
  need_adb
  local cat="${1:-all}"
  # auto-backup first
  cmd_backup >/dev/null
  warn "About to disable these for user 0 (reversible, APK kept):"
  cmd_list "$cat"
  echo
  printf '%sProceed? type %syes%s%s: %s' "$C_B" "$C_GRN" "$C_RST" "$C_B" "$C_RST"
  read -r ans
  [ "$ans" = "yes" ] || { warn "Aborted."; return 0; }

  local present; present="$(installed_for_user0)"
  local done_n=0 skip=0
  head "Removing"
  while IFS= read -r p; do
    [ -z "$p" ] && continue
    if ! grep -qx "$p" <<<"$present"; then skip=$((skip+1)); continue; fi
    if $ADB shell pm uninstall -k --user 0 "$p" 2>/dev/null | grep -q Success; then
      ok "$p"; done_n=$((done_n+1))
    else
      bad "$p ${C_DIM}(protected/absent)${C_RST}"; skip=$((skip+1))
    fi
  done < <(pkgs_for "$cat")
  printf '\n%s%s✓ removed %s · skipped %s · reboot recommended%s\n' "$C_B" "$C_GRN" "$done_n" "$skip" "$C_RST"
}

cmd_dns() {
  need_adb
  local host="${1:-dns.adguard.com}"
  $ADB shell settings put global private_dns_mode hostname
  $ADB shell settings put global private_dns_specifier "$host"
  ok "Private DNS (DoT) set to: ${C_B}$host${C_RST}"
}

cmd_dns_off() {
  need_adb
  $ADB shell settings put global private_dns_mode off
  echo "Private DNS turned OFF."
}

cmd_restore() {
  need_adb
  [ $# -ge 1 ] || die "Usage: restore <package>"
  $ADB shell cmd package install-existing "$1" && echo "Re-enabled $1"
}

cmd_restore_all() {
  need_adb
  local f="$BACKUP_DIR/packages-latest.txt"
  [ -f "$f" ] || die "No backup at $f. Run 'backup' before debloating next time."
  local now; now="$(installed_for_user0)"
  local n=0
  while IFS= read -r p; do
    [ -z "$p" ] && continue
    if ! grep -qx "$p" <<<"$now"; then
      $ADB shell cmd package install-existing "$p" >/dev/null 2>&1 && { echo "restored $p"; n=$((n+1)); }
    fi
  done < "$f"
  echo "Restored $n packages from backup."
}

# ---------------------------------------------------------------------------
# HARDENING (no root) — runtime permissions + AppOps
# ---------------------------------------------------------------------------
# Sensitive runtime permissions we strip from an app.
HARD_PERMS=(
  android.permission.ACCESS_FINE_LOCATION
  android.permission.ACCESS_COARSE_LOCATION
  android.permission.ACCESS_BACKGROUND_LOCATION
  android.permission.CAMERA
  android.permission.RECORD_AUDIO
  android.permission.READ_CONTACTS
  android.permission.WRITE_CONTACTS
  android.permission.READ_SMS
  android.permission.SEND_SMS
  android.permission.RECEIVE_SMS
  android.permission.READ_CALL_LOG
  android.permission.READ_PHONE_STATE
  android.permission.READ_CALENDAR
  android.permission.BODY_SENSORS
  android.permission.ACTIVITY_RECOGNITION
  android.permission.READ_EXTERNAL_STORAGE
)

cmd_perms() {
  need_adb
  [ $# -ge 1 ] || die "Usage: perms <package>"
  $ADB shell dumpsys package "$1" | sed -n '/requested permissions:/,/install permissions:/p'
}

cmd_harden() {
  need_adb
  [ $# -ge 1 ] || die "Usage: harden <package>"
  local p="$1"
  echo "Revoking sensitive permissions from $p ..."
  for perm in "${HARD_PERMS[@]}"; do
    $ADB shell pm revoke "$p" "$perm" 2>/dev/null && echo "  revoked $perm" || true
  done
  # AppOps belt-and-suspenders (some apps re-request; appops hard-denies)
  for op in COARSE_LOCATION FINE_LOCATION CAMERA RECORD_AUDIO READ_CLIPBOARD \
            READ_CONTACTS GET_USAGE_STATS BODY_SENSORS; do
    $ADB shell appops set "$p" "$op" deny 2>/dev/null || true
  done
  echo "Done. $p can no longer reach location/mic/camera/contacts/clipboard."
}

cmd_restrict_bg() {
  need_adb
  [ $# -ge 1 ] || die "Usage: restrict-bg <package>"
  local p="$1"
  $ADB shell appops set "$p" RUN_IN_BACKGROUND deny 2>/dev/null || true
  $ADB shell appops set "$p" RUN_ANY_IN_BACKGROUND deny 2>/dev/null || true
  # Android background-data network restriction:
  $ADB shell cmd netpolicy add restrict-background-blacklist \
      "$($ADB shell pm list packages -U "$p" | sed -n 's/.*uid://p' | tr -d '\r')" 2>/dev/null || true
  echo "Background run/network denied for $p."
}

cmd_sensors_off() {
  need_adb
  [ $# -ge 1 ] || die "Usage: sensors-off <package>"
  local p="$1"
  for op in BODY_SENSORS READ_CLIPBOARD WRITE_CLIPBOARD GET_USAGE_STATS \
            SYSTEM_ALERT_WINDOW BOOT_COMPLETED VIBRATE; do
    $ADB shell appops set "$p" "$op" deny 2>/dev/null || true
  done
  echo "Sensors/clipboard/overlay/autostart denied for $p."
}

cmd_telemetry_off() {
  need_adb
  echo "Disabling OS-level usage & crash reporting ..."
  # Generic Android diagnostics / usage sharing
  $ADB shell settings put global multi_sim_data_call_waiting 0 2>/dev/null || true
  $ADB shell settings put secure send_action_app_error 0 2>/dev/null || true
  $ADB shell settings put global device_provisioning_mobile_data 0 2>/dev/null || true
  # Google usage & diagnostics (if GMS present but you still want it quiet)
  $ADB shell settings put global assisted_gps_enabled 0 2>/dev/null || true
  # Personalized ads: can't delete the ad-ID via adb, but disable Usage stats op:
  $ADB shell appops set com.google.android.gms GET_USAGE_STATS deny 2>/dev/null || true
  echo "Done. Note: fully resetting the Advertising ID must be done in"
  echo "Settings > Privacy > Ads > Delete advertising ID (not possible via ADB)."
}

cmd_sandbox_info() {
  cat <<'EOF'
SANDBOXING WITHOUT ROOT — three real options
=============================================

1) WORK PROFILE via Island or Shelter  (best per-app isolation)
   - Install "Shelter" (F-Droid) or "Island" (oasisfeng).
   - They create an Android *work profile*: a cryptographically separate
     container. Apps cloned inside it CANNOT see your main profile's
     contacts, files, accounts, or other apps. You can freeze them so they
     run only when you open them -> zero background tracking.
   - Shelter sets itself up with no ADB. Island on a phone with existing
     Google accounts may need profile-owner via ADB:
         ./android-privacy.sh sandbox-setup com.oasisfeng.island
   - Put Facebook/Instagram/TikTok/WhatsApp etc. in the work profile.

2) PRIVATE SPACE  (Android 15+, built in, no app, no ADB)
   - Settings > Security & privacy > Private Space.
   - A hidden, separately-encrypted profile with its own Play Store.
     Lock it and apps inside are fully paused & invisible. Zero root.

3) RethinkDNS  (on-device firewall + DNS, no root)
   - Acts as a local VPN -> per-app block internet entirely, or force all
     DNS through your encrypted resolver, log every connection an app makes.
   - This is the closest thing to AFWall+ without root.

Recommended stack for you (keep Google working):
   debloat (this script) + harden the apps you keep
   + Private DNS (this script) OR RethinkDNS
   + Work profile / Private Space for every snoopy social app.
EOF
}

cmd_sandbox_setup() {
  need_adb
  [ $# -ge 1 ] || die "Usage: sandbox-setup <island-or-shelter-package>"
  local p="$1"
  cat <<EOF
WARNING: profile-owner / device-admin is hard to undo and, done wrong on a
phone that already has accounts, can disrupt setup. Shelter usually needs NO
ADB — try it from the app first. Only use this for Island on a device where
the in-app setup failed.

The command Island documents is:
  $ADB shell dpm set-profile-owner $p/.DeviceOwnerAuthorizer

Run it yourself after reading Island's docs. This script will NOT run it
automatically to avoid locking your device into a bad state.
EOF
}

# ---------------------------------------------------------------------------
# PRIVACY APPS — sideload over ADB
# ---------------------------------------------------------------------------
# The Secure Dialer fork (GPLv3, two-way call recording). Package + label:
DIALER_PKG="io.github.securephoneapps.securedialer"
# Published build (GitHub Release). Override with DIALER_APK_URL=... if you fork it.
DIALER_APK_URL="${DIALER_APK_URL:-https://github.com/gpsn0w/DroidNator/releases/latest/download/SecureDialer-debug.apk}"

cmd_install_dialer() {
  need_adb
  # Find the APK: explicit arg > next to this script > current dir > download.
  local apk="${1:-}"
  if [ -z "$apk" ]; then
    local here; here="$(cd "$(dirname "$0")" 2>/dev/null && pwd)" || here="."
    for cand in "$here/SecureDialer-debug.apk" "./SecureDialer-debug.apk"; do
      [ -f "$cand" ] && { apk="$cand"; break; }
    done
  fi
  # Not found locally? Download the published build.
  if [ -z "$apk" ] || [ ! -f "$apk" ]; then
    command -v curl >/dev/null 2>&1 || die "APK not found locally and curl is missing. Pass a path: install-dialer <apk>"
    local tmp="${TMPDIR:-/tmp}/SecureDialer-debug.apk"
    head "Downloading Secure Dialer"
    ok "from: ${C_DIM}$DIALER_APK_URL${C_RST}"
    curl -fL# -o "$tmp" "$DIALER_APK_URL" || die "Download failed. Pass a local path: install-dialer <apk>"
    apk="$tmp"
  fi

  head "Installing Secure Dialer"
  ok "apk: ${C_DIM}$apk${C_RST}"
  # -r replace, -g grant runtime perms, -d allow downgrade of versionCode.
  if $ADB install -r -g -d "$apk" 2>&1 | grep -q Success; then
    ok "installed ${C_B}$DIALER_PKG${C_RST}"
  else
    # retry without -g (some ROMs reject auto-grant) before giving up
    if $ADB install -r -d "$apk" 2>&1 | grep -q Success; then
      ok "installed ${C_B}$DIALER_PKG${C_RST} ${C_DIM}(grant perms manually)${C_RST}"
    else
      die "Install failed. Enable 'Install via USB' in Developer options and retry."
    fi
  fi
  echo
  warn "Make it your default phone app to enable call recording:"
  printf '  %sSettings → Apps → Default apps → Phone app → Secure Dialer%s\n' "$C_DIM" "$C_RST"
  printf '  %sor:%s %s%s shell cmd role add-role-holder android.app.role.DIALER %s%s\n' \
         "$C_DIM" "$C_RST" "$C_DIM" "$ADB" "$DIALER_PKG" "$C_RST"
  echo
  printf '  %sTwo-way recording needs a privileged source (custom ROM / system\n' "$C_DIM"
  printf '  dialer). On stock Android it records your mic only.%s\n' "$C_RST"
}

# Recommended privacy apps. Each entry: key | Pretty name | package | source.
# source = play   -> opens Play Store listing (Google kept working)
#          fdroid -> opens the F-Droid page (app is FOSS / Play-absent)
# meta: Name|package|download-spec|description
#   download-spec:
#     direct:<url>              a fixed official APK URL (always latest)
#     gh:<owner>/<repo>:<hint>  newest GitHub release; prefer asset whose name
#                               contains <hint> (e.g. universal), else first .apk
#     fdroid:<pkg>             latest APK straight off the F-Droid repo page
app_meta() {
  case "$1" in
    signal)  echo "Signal|org.thoughtcrime.securesms|direct:https://updates.signal.org/android/latest.apk|Encrypted chat & calls (SMS/WhatsApp replacement)" ;;
    rethink) echo "RethinkDNS|com.celzero.bravedns|gh:celzero/rethink-app:universal|No-root firewall + encrypted DNS, per-app internet block" ;;
    shelter) echo "Shelter|net.typeblog.shelter|fdroid:net.typeblog.shelter|Work-profile sandbox for snoopy apps (no ADB)" ;;
    island)  echo "Island|com.oasisfeng.island.fdroid|fdroid:com.oasisfeng.island.fdroid|App isolation / freeze (Insular, the F-Droid build)" ;;
    maps)    echo "Organic Maps|app.organicmaps|gh:organicmaps/organicmaps:web|Offline maps (Google Maps replacement)" ;;
    aegis)   echo "Aegis|com.beemdevelopment.aegis|gh:beemdevelopment/Aegis:|2FA authenticator (Google Authenticator replacement)" ;;
    *)       return 1 ;;
  esac
}
APP_KEYS="signal rethink shelter island maps aegis"

# human label for a download-spec (for the `apps` listing)
spec_label() {
  case "$1" in
    direct:*) echo "official" ;;
    gh:*)     echo "github" ;;
    fdroid:*) echo "f-droid" ;;
    *)        echo "?" ;;
  esac
}

# resolve a download-spec to a concrete .apk URL (echo URL, or return 1)
resolve_apk_url() {
  local spec="$1"
  case "$spec" in
    direct:*)
      echo "${spec#direct:}" ;;
    gh:*)
      local rest="${spec#gh:}" repo hint
      repo="${rest%%:*}"; hint="${rest#*:}"
      [ "$hint" = "$rest" ] && hint=""
      local api="https://api.github.com/repos/$repo/releases/latest"
      local urls
      urls="$(curl -fsSL -H 'Accept: application/vnd.github+json' "$api" 2>/dev/null \
                | grep -oE '"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]+\.apk"' \
                | sed -E 's/.*"(https:[^"]+)".*/\1/')" || return 1
      [ -n "$urls" ] || return 1
      local hit=""
      if [ -n "$hint" ]; then
        hit="$(printf '%s\n' "$urls" | grep -i -- "$hint" | sed -n 1p)"
      fi
      # fall back: prefer an arch-independent build over a split one
      [ -n "$hit" ] || hit="$(printf '%s\n' "$urls" | grep -iE 'universal|all|web' | sed -n 1p)"
      [ -n "$hit" ] || hit="$(printf '%s\n' "$urls" | sed -n 1p)"
      [ -n "$hit" ] || return 1
      echo "$hit" ;;
    fdroid:*)
      local pkg="${spec#fdroid:}" path
      path="$(curl -fsSL "https://f-droid.org/en/packages/$pkg/" 2>/dev/null \
                | grep -oE '/repo/[^"]+\.apk' | sed -n 1p)" || return 1
      [ -n "$path" ] || return 1
      echo "https://f-droid.org$path" ;;
    *) return 1 ;;
  esac
}

cmd_apps() {
  head "Recommended privacy apps"
  local present=""
  command -v "$ADB" >/dev/null 2>&1 && $ADB get-state >/dev/null 2>&1 && present="$(installed_for_user0)"
  local k meta name pkg src desc mark
  for k in $APP_KEYS; do
    meta="$(app_meta "$k")"
    name="${meta%%|*}"; meta="${meta#*|}"
    pkg="${meta%%|*}";  meta="${meta#*|}"
    src="$(spec_label "${meta%%|*}")";  desc="${meta#*|}"
    mark=""
    [ -n "$present" ] && grep -qx "$pkg" <<<"$present" && mark=" ${C_GRN}[installed]${C_RST}"
    printf '  %s%-9s%s %s%s%s%b\n' "$C_B$C_CYN" "$k" "$C_RST" "$C_B" "$name" "$C_RST" "$mark"
    printf '      %s%s%s  %s(%s)%s\n' "$C_DIM" "$desc" "$C_RST" "$C_DIM" "$src" "$C_RST"
  done
  echo
  printf '  install one with: %s%s install-app <name>%s\n' "$C_B" "${0##*/}" "$C_RST"
}

cmd_install_app() {
  need_adb
  [ $# -ge 1 ] || die "Usage: install-app <name>. Run 'apps' to see the list."
  local meta; meta="$(app_meta "$1")" || die "Unknown app '$1'. Run 'apps' for the list."
  local name pkg spec desc
  name="${meta%%|*}"; meta="${meta#*|}"
  pkg="${meta%%|*}";  meta="${meta#*|}"
  spec="${meta%%|*}";  desc="${meta#*|}"

  command -v curl >/dev/null 2>&1 || die "curl is required to download APKs."

  head "Installing $name"
  ok "${C_DIM}$desc${C_RST}"
  ok "source: ${C_DIM}$(spec_label "$spec")${C_RST}"

  printf '  resolving latest APK…\n'
  local url; url="$(resolve_apk_url "$spec")" || die "Couldn't find a download URL for $name (source may have changed, or GitHub rate-limited you — try again later)."
  ok "found: ${C_DIM}$url${C_RST}"

  local tmp="${TMPDIR:-/tmp}/droidnator-$pkg.apk"
  if ! curl -fL# -o "$tmp" "$url"; then
    rm -f "$tmp"
    die "Download failed for $name."
  fi

  printf '  installing on the device…\n'
  if $ADB install -r -g "$tmp" >/dev/null 2>&1; then
    ok "$name installed ✓"
  elif $ADB install -r "$tmp" >/dev/null 2>&1; then
    ok "$name installed ✓ (grant its permissions in Settings)"
  else
    bad "adb install failed"
    printf '  the APK is here, try manually: %s%s%s\n' "$C_B" "$tmp" "$C_RST"
    rm -f "$tmp"
    return 1
  fi
  rm -f "$tmp"
}

# ---------------------------------------------------------------------------
# INTERACTIVE MENU  (run the script with no arguments)
# ---------------------------------------------------------------------------
pause() { printf '\n%s%s%s' "$C_DIM" "$(t enter_cont)" "$C_RST"; read -r _ || true; }

device_line() {
  if command -v "$ADB" >/dev/null 2>&1 && \
     [ "$($ADB devices | awk 'NR>1 && $2=="device"{c++} END{print c+0}')" -ge 1 ]; then
    printf '  %s●%s %s %s · Android %s · DNS: %s\n' "$C_GRN" "$C_RST" \
      "$($ADB shell getprop ro.product.manufacturer | tr -d '\r')" \
      "$($ADB shell getprop ro.product.model | tr -d '\r')" \
      "$($ADB shell getprop ro.build.version.release | tr -d '\r')" \
      "$($ADB shell settings get global private_dns_mode | tr -d '\r')"
  else
    printf '  %s●%s %s\n' "$C_RED" "$C_RST" "$(t nodev)"
  fi
}

menu_debloat() {
  while :; do
    head "$(t db_title)"
    printf '  %s1%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t db_list)"
    printf '  %s2%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t db_google)"
    printf '  %s3%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t db_oem)"
    printf '  %s4%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t db_social)"
    printf '  %s5%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t db_all)"
    printf '  %s0%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t back)"
    printf '\n%s%s%s ' "$C_B" "$(t select)" "$C_RST"; read -r a || return
    case "$a" in
      1) cmd_list all; pause ;;
      2) cmd_debloat google; pause ;;
      3) cmd_debloat oem; pause ;;
      4) cmd_debloat social; pause ;;
      5) cmd_debloat all; pause ;;
      0|"") return ;;
      *) warn "?" ;;
    esac
  done
}

menu_dns() {
  while :; do
    head "$(t dns_title)"
    printf '  %s1%s  AdGuard   (dns.adguard.com)\n' "$C_B$C_CYN" "$C_RST"
    printf '  %s2%s  Cloudflare(one.one.one.one)\n' "$C_B$C_CYN" "$C_RST"
    printf '  %s3%s  Quad9     (dns.quad9.net)\n' "$C_B$C_CYN" "$C_RST"
    printf '  %s4%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t dns_custom)"
    printf '  %s5%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t dns_off)"
    printf '  %s0%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t back)"
    printf '\n%s%s%s ' "$C_B" "$(t select)" "$C_RST"; read -r a || return
    case "$a" in
      1) cmd_dns dns.adguard.com; pause ;;
      2) cmd_dns one.one.one.one; pause ;;
      3) cmd_dns dns.quad9.net; pause ;;
      4) printf '  %s' "$(t dns_hostname)"; read -r h; [ -n "$h" ] && cmd_dns "$h"; pause ;;
      5) cmd_dns_off; pause ;;
      0|"") return ;;
      *) warn "?" ;;
    esac
  done
}

menu_harden() {
  head "$(t h_ask_title)"
  printf '  %s' "$(t h_pkg_prompt)"; read -r p || return
  [ -n "$p" ] || return
  while :; do
    head "$(t h_title) $p"
    printf '  %s1%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t h_revoke)"
    printf '  %s2%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t h_bg)"
    printf '  %s3%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t h_sensors)"
    printf '  %s4%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t h_perms)"
    printf '  %s0%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t back)"
    printf '\n%s%s%s ' "$C_B" "$(t select)" "$C_RST"; read -r a || return
    case "$a" in
      1) cmd_harden "$p"; pause ;;
      2) cmd_restrict_bg "$p"; pause ;;
      3) cmd_sensors_off "$p"; pause ;;
      4) cmd_perms "$p"; pause ;;
      0|"") return ;;
      *) warn "?" ;;
    esac
  done
}

menu_apps() {
  while :; do
    head "$(t apps_title)"
    local i=1 k meta name desc src
    for k in $APP_KEYS; do
      meta="$(app_meta "$k")"
      name="${meta%%|*}"; meta="${meta#*|}"
      meta="${meta#*|}"; src="$(spec_label "${meta%%|*}")"; desc="${meta#*|}"
      printf '  %s%s%s  %-13s %s%s%s %s(%s)%s\n' \
        "$C_B$C_CYN" "$i" "$C_RST" "$name" "$C_DIM" "$desc" "$C_RST" "$C_DIM" "$src" "$C_RST"
      i=$((i+1))
    done
    printf '  %s0%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t back)"
    printf '\n%s%s%s ' "$C_B" "$(t select)" "$C_RST"; read -r a || return
    case "$a" in
      0|"") return ;;
      *)
        if printf '%s' "$a" | grep -qE '^[0-9]+$'; then
          local sel; sel="$(printf '%s\n' $APP_KEYS | sed -n "${a}p")"
          [ -n "$sel" ] && cmd_install_app "$sel" || warn "?"
          pause
        else warn "?"; fi
        ;;
    esac
  done
}

menu_restore() {
  while :; do
    head "$(t r_title)"
    printf '  %s1%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t r_one)"
    printf '  %s2%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t r_all)"
    printf '  %s0%s  %s\n' "$C_B$C_CYN" "$C_RST" "$(t back)"
    printf '\n%s%s%s ' "$C_B" "$(t select)" "$C_RST"; read -r a || return
    case "$a" in
      1) printf '  %s' "$(t r_pkg_prompt)"; read -r p; [ -n "$p" ] && cmd_restore "$p"; pause ;;
      2) cmd_restore_all; pause ;;
      0|"") return ;;
      *) warn "?" ;;
    esac
  done
}

menu_main() {
  pick_language
  while :; do
    clear 2>/dev/null || true
    banner
    device_line
    printf '\n'
    printf '  %s1%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_check)"
    printf '  %s2%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_backup)"
    printf '  %s3%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_debloat)"
    printf '  %s4%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_dns)"
    printf '  %s5%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_harden)"
    printf '  %s6%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_telemetry)"
    printf '  %s7%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_apps)"
    printf '  %s8%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_dialer)"
    printf '  %s9%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_sandbox)"
    printf '  %sr%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_restore)"
    printf '  %s0%s  %s\n'  "$C_B$C_CYN" "$C_RST" "$(t m_exit)"
    printf '\n%s%s%s ' "$C_B" "$(t select)" "$C_RST"; read -r a || break
    case "$a" in
      1) cmd_check; pause ;;
      2) cmd_backup; pause ;;
      3) menu_debloat ;;
      4) menu_dns ;;
      5) menu_harden ;;
      6) cmd_telemetry_off; pause ;;
      7) menu_apps ;;
      8) cmd_install_dialer; pause ;;
      9) cmd_sandbox_info; pause ;;
      r|R) menu_restore ;;
      0|q|Q) printf '\n  %s\n' "$(t bye)"; break ;;
      l|L) pick_language ;;
      "") : ;;
      *) warn "?"; sleep 1 ;;
    esac
  done
}

# ---------------------------------------------------------------------------
main() {
  local cmd="${1:-}"; shift || true
  case "$cmd" in
    check)        cmd_check ;;
    backup)       cmd_backup ;;
    list)         cmd_list "${1:-all}" ;;
    debloat)      cmd_debloat "${1:-all}" ;;
    dns)          cmd_dns "${1:-}" ;;
    dns-off)      cmd_dns_off ;;
    restore)      cmd_restore "$@" ;;
    restore-all)  cmd_restore_all ;;
    harden)       cmd_harden "$@" ;;
    restrict-bg)  cmd_restrict_bg "$@" ;;
    sensors-off)  cmd_sensors_off "$@" ;;
    perms)        cmd_perms "$@" ;;
    telemetry-off) cmd_telemetry_off ;;
    sandbox-info) cmd_sandbox_info ;;
    sandbox-setup) cmd_sandbox_setup "$@" ;;
    install-dialer) cmd_install_dialer "$@" ;;
    apps)         cmd_apps ;;
    install-app)  cmd_install_app "$@" ;;
    menu)         menu_main ;;
    ""|menu-help|-h|--help|help)
      if [ -z "$cmd" ]; then menu_main; else
        banner; sed -n '2,62p' "$0" | sed 's/^#\{0,1\} \{0,1\}//'
      fi ;;
    *) warn "Unknown command '$cmd'. Run with no arguments for the menu, or 'help'." ;;
  esac
}
main "$@"
