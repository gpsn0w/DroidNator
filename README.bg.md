# DroidNator

🌐 [English](README.md) · **Български**

**Универсален, no-root Android debloat и privacy hardening — през ADB.**
Работи на **всеки** телефон (Samsung, Xiaomi, OnePlus, Pixel…), без root, без
отключен bootloader. **Запазва Google Play Services / Play Store / Pay / известията
работещи** — маха само bloatware и телеметрия и заключва това, което оставяш.

Направено от [gpsn0w](https://github.com/gpsn0w) и Claude · *Keep Privacy First*

```
 ____                _      _  _   _         _
|  _ \  _ __   ___  (_)  __| || \ | |  __ _ | |_    ___   _ __
| | | || '__| / _ \ | | / _` ||  \| | / _` || __|  / _ \ | '__|
| |_| || |   | (_) || || (_| || |\  || (_| || |_  | (_) || |
|____/ |_|    \___/ |_| \__,_||_| \_| \__,_| \__|  \___/ |_|

      [ Universal Android Privacy Tool ] v2.0
```

## Бърз старт (one-liner)

**Mac / Linux**
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/gpsn0w/DroidNator/main/install.sh)
```

**Windows (PowerShell)**
```powershell
irm https://raw.githubusercontent.com/gpsn0w/DroidNator/main/install.ps1 | iex
```

Инсталаторът проверява за **ADB** (и предлага да го инсталира през Homebrew / apt / dnf /
pacman / zypper на *nix, или winget / choco / scoop на Windows), после тегли toolkit-а
и отваря **интерактивно меню**. При пускане първо избираш език (English / Български).

## Ръчно използване

Свали, после:

```bash
# Mac / Linux
bash android-privacy.sh            # интерактивно меню
```
```powershell
# Windows
.\android-privacy.ps1              # интерактивно меню
```

## Меню

```
  1  Провери устройството
  2  Архивирай списъка с пакети
  3  Разчистване (премахни bloat)   -> google / oem / social / all
  4  Частен DNS                     -> AdGuard / Cloudflare / Quad9 / собствен / изкл.
  5  Заключи приложение             -> отнеми права / спри фон / откажи сензори
  6  Телеметрия ИЗКЛ. (цялата система)
  7  Privacy приложения             -> Signal / RethinkDNS / Shelter / Island / Maps / Aegis
  8  Инсталирай Secure Dialer
  9  Sandbox ръководство
  r  Възстанови / върни
  0  Изход
```

## Команден ред (за скриптове)

```
check | backup | list [cat] | debloat [cat] | dns [host] | dns-off
restore <pkg> | restore-all | harden <pkg> | restrict-bg <pkg> | sensors-off <pkg>
perms <pkg> | telemetry-off | sandbox-info | install-dialer [apk]
apps | install-app <name>

Категории: google  oem  social  all   (по подразбиране: all)
```

## Как работи „премахването" (и как се връща)

Debloat изпълнява `pm uninstall -k --user 0 <pkg>`:

- деинсталира приложението **само за потребител 0** и **запазва APK-то** (`-k`) —
  нищо не се трие от диска;
- преди всяко разчистване автоматично се пази резервно копие на списъка с пакети;
- **`restore <pkg>`** или **`restore-all`** връща всичко мигновено, а factory reset
  връща всичко обратно.

**Никога не се пипат** (за да работи Google): `com.google.android.gms` (Play Services),
`com.android.vending` (Play Store), `com.google.android.gsf`, основната телефония.

## Заключване и sandboxing (без root)

- Отнема runtime права + AppOps на всяко приложение (локация, камера, микрофон,
  контакти, SMS, сензори, клипборд, фонова мрежа).
- Задава криптиран **Частен DNS (DoT)** за цялата система.
- Насоки за изолация през **работен профил** (Shelter / Island), **Private Space**
  (Android 15+) и on-device firewall с **RethinkDNS**.

## Изисквания

- [Android platform-tools (ADB)](https://developer.android.com/tools/releases/platform-tools)
  — инсталаторът може да ти ги настрои.
- На телефона: **Настройки → Опции за програмисти → USB debugging**, после разреши компютъра.

## Безопасност

Всичко е **обратимо** и **без root**. Toolkit-ът никога не трие APK-та, никога не
пипа Google Play Services и пита преди да махне нещо. Двустранният запис на разговори
в опционалния **Secure Dialer** иска привилегирован аудио източник (custom ROM / системен
дайлер); на stock Android записва само твоя микрофон.

## Лиценз

**Собственически — Copyright © 2026 Gabriel Zhechev ([gpsn0w](https://github.com/gpsn0w)).
Всички права запазени.** Можеш да разглеждаш кода и да го пускаш непроменен за твоя
лична употреба. Копиране, модифициране, преразпространяване или представяне като твое е
**забранено** без писмено разрешение. Виж [LICENSE](LICENSE).

> Хранилището е публично само за да могат инсталаторите да дърпат скриптовете. Публичната
> видимост **не** прави кода свободен за преизползване — лицензът по-горе важи.
