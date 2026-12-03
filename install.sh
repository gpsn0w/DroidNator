#!/usr/bin/env bash
# Android Privacy — one-line installer for Mac/Linux
#   bash <(curl -fsSL https://raw.githubusercontent.com/gpsn0w/android-privacy/main/install.sh)
#
# (c) 2026 Gabriel Zhechev (gpsn0w). All Rights Reserved. See LICENSE.
#
# Checks for ADB (offers to install it), then downloads the toolkit and runs it.
# No root. Keeps Google Play Services working.

set -u

# --- where the toolkit lives (edit if you fork it) -------------------------
REPO="${APRIV_REPO:-gpsn0w/android-privacy}"
BRANCH="${APRIV_BRANCH:-main}"
RAW="https://raw.githubusercontent.com/$REPO/$BRANCH/android-privacy.sh"

clear 2>/dev/null || true
cat <<'EOF'

   ____                _      _  _   _         _
  |  _ \  _ __   ___  (_)  __| || \ | |  __ _ | |_    ___   _ __
  | | | || '__| / _ \ | | / _` ||  \| | / _` || __|  / _ \ | '__|
  | |_| || |   | (_) || || (_| || |\  || (_| || |_  | (_) || |
  |____/ |_|    \___/ |_| \__,_||_| \_| \__,_| \__|  \___/ |_|

      [ Universal Android Privacy Tool ] v2.0
                  Made by gpsn0w & Claude
                      Keep Privacy First
  ============================================================
EOF
echo

install_adb_manual() {
  cat <<'EOF'

  ┌─────────────────────────────────────────────┐
  │          HOW TO INSTALL ADB MANUALLY          │
  ├─────────────────────────────────────────────┤
  │  1. Download Android Platform Tools:          │
  │     https://developer.android.com/tools/      │
  │     releases/platform-tools                   │
  │  2. Extract the ZIP, e.g. to ~/platform-tools │
  │  3. Add it to your PATH, then re-run this.     │
  └─────────────────────────────────────────────┘
EOF
}

# --- ensure adb ------------------------------------------------------------
if ! command -v adb >/dev/null 2>&1; then
  echo "[!] ADB not found on this system."
  echo
  read -r -p "    Install ADB now? [y/N]: " yn
  case "$yn" in
    [yY]|[yY][eE][sS])
      echo
      if [[ "$OSTYPE" == "darwin"* ]]; then
        if command -v brew >/dev/null 2>&1; then
          echo "[*] Installing via Homebrew…"
          brew install android-platform-tools
        else
          echo "[!] Homebrew not found. Install it first:"
          echo '    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
          echo "    then:  brew install android-platform-tools"
          install_adb_manual; exit 1
        fi
      elif command -v apt >/dev/null 2>&1; then
        echo "[*] Installing via apt…"; sudo apt update && sudo apt install -y adb
      elif command -v dnf >/dev/null 2>&1; then
        echo "[*] Installing via dnf…"; sudo dnf install -y android-tools
      elif command -v pacman >/dev/null 2>&1; then
        echo "[*] Installing via pacman…"; sudo pacman -S --noconfirm android-tools
      elif command -v zypper >/dev/null 2>&1; then
        echo "[*] Installing via zypper…"; sudo zypper install -y android-tools
      else
        echo "[!] No supported package manager found."; install_adb_manual; exit 1
      fi
      echo; echo "[+] ADB installed!"; echo
      ;;
    *)
      echo; echo "[!] ADB is required."; install_adb_manual; exit 0 ;;
  esac
fi

# --- download the toolkit and run it in memory -----------------------------
echo "[*] Loading Android Privacy…"
echo
SCRIPT="$(curl -fsSL "$RAW" 2>/dev/null)"
if [ -z "$SCRIPT" ]; then
  echo "[!] Download failed. Check your connection or the repo URL:"
  echo "    $RAW"
  exit 1
fi
bash <(printf '%s\n' "$SCRIPT")
