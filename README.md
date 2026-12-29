# TahoeOS 26 — Arch Linux ISO Blueprint

A complete, reproducible **Archiso** build project that produces a bootable `x86_64` Linux ISO styled after **macOS Tahoe 26 (Liquid Glass)** using KDE Plasma 6 (Wayland), Kvantum transparency/blur, and the upstream `vinceliuice` MacTahoe themes.

> **Important honesty note:** This is a Linux OS styled to look and behave like macOS Tahoe 26—not a literal binary clone of Apple's proprietary XNU kernel, AppKit, or Metal frameworks. It runs Linux/ELF apps (plus Flatpak) and includes `archinstall` for installing to disk.

## What's Included

- **Base OS:** Arch Linux (`releng` Archiso base, UEFI + BIOS bootable, fast `zstd` squashfs)
- **Desktop:** KDE Plasma 6 (Wayland) with SDDM auto-login (`tahoe` / password `tahoe`)
- **Visual Stack (custom Tahoe 26 assets + upstream GitHub themes):**
  - Pre-generated high-res **Tahoe 26 Light/Azure & Dark satin wave** wallpapers (`3840x2160` + `1920x1080` fast VM variant), alpine mountain photo widget asset, emblems, and glossy glass icon/folder SVGs in `/usr/share/tahoe-assets/`
  - `vinceliuice/MacTahoe-kde` (Plasma style, color schemes, Aurorae window decorations, Kvantum `MacTahoeLight` / `MacTahoeDark`, SDDM 6.0 theme with Tahoe wave background)
  - `vinceliuice/MacTahoe-icon-theme` (icons + tint variants + `MacTahoe-cursors` / `MacTahoe-dark-cursors`)
  - `vinceliuice/MacTahoe-gtk-theme` (matching Light/Dark GTK3/GTK4/Libadwaita theme with blur support + Safari-style Firefox theme)
- **macOS Tahoe 26 UX & Shell Suite:**
  - Left-side traffic-light window controls (`XIA`), crisp Inter + JetBrains Mono Nerd Font typography, `AnimationDurationFactor=0.45`
  - Slim translucent top menu bar (Tahoe emblem + global app menu + user switcher, Live Activities, tray, Spotlight, Control Center, 12h clock)
  - Centered floating capsule bottom dock (`dodgewindows` — visible at boot) with Downloads stack & Trash
  - Floating Weather (58° San Francisco), AI Quick Actions & Mountain Photo desktop widgets (`tahoe-widgets`)
  - Floating translucent Control Center (`tahoe-control-center`) with customization drawer, Spotlight (`tahoe-spotlight`), Live Activities (`tahoe-live-activity`), Game Overlay (`tahoe-game-overlay`), Folder Customizer (`tahoe-folder-style`), Journal (`tahoe-journal`), Shortcuts (`tahoe-shortcuts`), and About & Liquid Glass Studio (`tahoe-about`)
  - VirtualBox 7.2 VMSVGA smoothness & reliability guards (`tahoe-perf-tune`, `zram-generator`, `xf86-video-vmware`, `KWIN_FORCE_SW_CURSOR=1`, disabled `baloo` indexing & `*-wait-online.service` delays)
  - TahoeOS 26 `/etc/os-release`, boot menu labels, and `zsh` + Starship + `fastfetch` branding

## How to Build the `.iso` File

Because building a bootable Linux ISO requires Linux kernel tools (`mkarchiso`, `xorriso`, `mksquashfs`), you have three ways to compile it:

### Option 1 — GitHub Actions Cloud Build (No local Linux required)
1. Push this `tahoe-os/` folder to a new GitHub repository.
2. Open the **Actions** tab → **Build TahoeOS 26 ISO** → **Run workflow**.
3. Wait ~10–15 minutes, then download the **`tahoeos-26-iso`** artifact containing `tahoeos-26-<date>-x86_64.iso`.

### Option 2 — Docker Desktop on Windows
With Docker Desktop running (Linux containers, WSL2 backend):
```powershell
cd c:\startup\tahoe-os
.\build-with-docker.ps1
```
Output ISO appears in `c:\startup\tahoe-os\out\`.

### Option 3 — Native Arch Linux / WSL2 Arch
```bash
sudo ./build.sh
```
Output ISO appears in `./out/`.

## Testing the ISO
Flash the `.iso` to a USB stick with **Rufus** / **balenaEtcher**, or boot it in **VirtualBox**, **VMware**, or **QEMU** with at least 4 GB RAM and 3D acceleration enabled so KWin blur renders smoothly.

## Post-Boot Notes
- **Live credentials:** user `tahoe`, password `tahoe` (passwordless `sudo` enabled).
- **Install to disk:** open Konsole and run `sudo archinstall`.
- **Enhanced Liquid Glass refraction (optional):** after installing to disk, you can install `kwin-effects-forceblur` or `better-blur` from AUR for extra refraction/force-blur on third-party GTK/Electron windows.
