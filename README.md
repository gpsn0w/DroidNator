# DroidNator

🌐 **English** · [Български](README.bg.md)

**Universal, no-root Android debloat & privacy hardening — over ADB.**
Works on **any** phone (Samsung, Xiaomi, OnePlus, Pixel…), no root, no unlocked
bootloader. **Keeps Google Play Services / Play Store / Pay / notifications working** —
it only removes bloatware & telemetry and hardens what you keep.

Made by [gpsn0w](https://github.com/gpsn0w) & Claude · *Keep Privacy First*

```
 ____                _      _  _   _         _
|  _ \  _ __   ___  (_)  __| || \ | |  __ _ | |_    ___   _ __
| | | || '__| / _ \ | | / _` ||  \| | / _` || __|  / _ \ | '__|
| |_| || |   | (_) || || (_| || |\  || (_| || |_  | (_) || |
|____/ |_|    \___/ |_| \__,_||_| \_| \__,_| \__|  \___/ |_|

      [ Universal Android Privacy Tool ] v2.0
```

## Quick start (one-liner)

**Mac / Linux**
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/gpsn0w/DroidNator/main/install.sh)
```

**Windows (PowerShell)**
```powershell
irm https://raw.githubusercontent.com/gpsn0w/DroidNator/main/install.ps1 | iex
```

The installer checks for **ADB** (and offers to install it via Homebrew / apt / dnf /
pacman / zypper on *nix, or winget / choco / scoop on Windows), then downloads the
toolkit and opens an **interactive menu**.

## Manual use

Download, then:

```bash
# Mac / Linux
bash android-privacy.sh            # interactive menu
```
```powershell
# Windows
.\android-privacy.ps1              # interactive menu
```

## Menu

```
  1  Check device
  2  Backup package list
  3  Debloat  (remove bloat)      -> google / oem / social / all
  4  Private DNS                  -> AdGuard / Cloudflare / Quad9 / custom / off
  5  Harden an app                -> revoke perms / block background / deny sensors
  6  Telemetry OFF (OS-wide)
  7  Privacy apps (install)       -> Signal / RethinkDNS / Shelter / Island / Maps / Aegis
  8  Install Secure Dialer
  9  Sandbox guide
  r  Restore / undo
  0  Exit
```

## Command-line (for scripting)

```
check | backup | list [cat] | debloat [cat] | dns [host] | dns-off
restore <pkg> | restore-all | harden <pkg> | restrict-bg <pkg> | sensors-off <pkg>
perms <pkg> | telemetry-off | sandbox-info | install-dialer [apk]
apps | install-app <name>

Categories: google  oem  social  all   (default: all)
```

## How "remove" works (and how to undo it)

Debloat runs `pm uninstall -k --user 0 <pkg>`:

- uninstalls the app **only for user 0** and **keeps the APK** (`-k`) — nothing is
  deleted from disk;
- a backup of your package list is saved automatically before every debloat;
- **`restore <pkg>`** or **`restore-all`** re-enables anything instantly, and a
  factory reset brings everything back.

**Never touched** (so Google keeps working): `com.google.android.gms` (Play Services),
`com.android.vending` (Play Store), `com.google.android.gsf`, core telephony.

## Hardening & sandboxing (no root)

- Revoke runtime permissions + AppOps for any app (location, camera, mic, contacts,
  SMS, sensors, clipboard, background network).
- Set encrypted **Private DNS (DoT)** system-wide.
- Guides to **work-profile** isolation (Shelter / Island), **Private Space**
  (Android 15+) and **RethinkDNS** on-device firewall.

## Requirements

- [Android platform-tools (ADB)](https://developer.android.com/tools/releases/platform-tools)
  — the installer can set this up for you.
- On the phone: **Settings → Developer options → USB debugging**, then authorize the PC.

## Safety

Everything is **reversible** and **no-root**. The toolkit never deletes APKs, never
touches Google Play Services, and asks before removing anything. Two-way call recording
in the optional **Secure Dialer** needs a privileged audio source (custom ROM / system
dialer); on stock Android it records your microphone only.

## License

**Proprietary — Copyright © 2026 Gabriel Zhechev ([gpsn0w](https://github.com/gpsn0w)).
All Rights Reserved.** You may view the source and run it unmodified for your own
personal use. Copying, modifying, redistributing, or passing it off as your own is
**prohibited** without written permission. See [LICENSE](LICENSE).

> The repository is public only so the installers can fetch the scripts. Public
> visibility does **not** make the code free to reuse — the license above still applies.
