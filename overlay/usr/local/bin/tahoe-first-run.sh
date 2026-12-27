#!/usr/bin/env bash
set -euo pipefail

STAMP="${HOME}/.config/.tahoe-26-v5-initialized"
if [[ -f "${STAMP}" ]]; then
  exit 0
fi

QDBUS="$(command -v qdbus6 || command -v qdbus || true)"
if [[ -z "${QDBUS}" ]]; then
  exit 0
fi

for _ in $(seq 1 30); do
  if "${QDBUS}" org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

# Detect VirtualBox / hypervisor OR pure software rendering so we NEVER crash KWin
# with conflicting dual OpenGL shader hooks (better_blur_dx + shapecorners).
VIRT_TYPE="$(systemd-detect-virt 2>/dev/null || echo none)"
IS_VM=0
case "${VIRT_TYPE}" in
  oracle|vmware|qemu|kvm|virtualbox|bochs|microsoft|xen) IS_VM=1 ;;
esac

IS_SW_RENDER=0
if command -v glxinfo >/dev/null 2>&1; then
  GL_INFO="$(glxinfo -B 2>/dev/null || true)"
  if echo "${GL_INFO}" | grep -qiE "llvmpipe|softpipe|Accelerated:[[:space:]]*no"; then
    IS_SW_RENDER=1
  fi
fi

# Apply v2 Dark Liquid Glass defaults + full TahoeOS 26 features
if command -v kwriteconfig6 >/dev/null 2>&1; then
  kwriteconfig6 --file kdeglobals --group General --key ColorScheme "MacTahoeDark"
  kwriteconfig6 --file kdeglobals --group General --key font "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group General --key fixed "JetBrainsMono Nerd Font,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group General --key menuFont "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group General --key toolBarFont "Inter,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group WM --key activeFont "Inter,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group Icons --key Theme "MacTahoe-dark"
  kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage "com.github.vinceliuice.MacTahoe-Dark"
  kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle "kvantum-dark"
  kwriteconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor "0.5"
  kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme "MacTahoe-cursors"
  kwriteconfig6 --file kcminputrc --group Mouse --key cursorSize "24"
  kwriteconfig6 --file krunnerrc --group General --key FreeFloating true
  kwriteconfig6 --file plasmarc --group Theme --key name "MacTahoe-Dark"
  kwriteconfig6 --file konsolerc --group "Desktop Entry" --key DefaultProfile "TahoeDark.profile"

  # KWin MacTahoe Dark titlebars + left traffic-light buttons
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "XIA"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSize "None"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSizeAuto "false"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library "org.kde.kwin.aurorae"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "__aurorae__svg__MacTahoe-Dark"
  kwriteconfig6 --file kwinrc --group Compositing --key LatencyPolicy "Medium"
  kwriteconfig6 --file kwinrc --group Plugins --key magiclampEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key scaleEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key slideEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key translucencyEnabled true

  if [[ "${IS_VM}" -eq 1 || "${IS_SW_RENDER}" -eq 1 ]]; then
    # Crash-proof, smooth VirtualBox Liquid Glass (native KWin blur + contrast)
    kwriteconfig6 --file kwinrc --group Plugins --key better_blur_dxEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
    kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled true
    kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength 11
    kwriteconfig6 --file kwinrc --group Effect-blur --key NoiseStrength 1
  else
    # Bare-metal GPU: Better Blur DX alone (refraction + built-in 22px corner radius)
    kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled false
    kwriteconfig6 --file kwinrc --group Plugins --key better_blur_dxEnabled true
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key BlurStrength 11
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key NoiseStrength 1
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionStrength 18
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionEdgeSize 18
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionCornerRadius 22
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionRGBFringing 2
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key CornerRadius 22
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key Brightness 105
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key Contrast 104
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key Saturation 148
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key ForceContrastParams true
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key BlurCacheRateLimit 16
  fi

  # Register global shortcuts for Spotlight & Control Center
  kwriteconfig6 --file kglobalshortcutsrc --group "tahoe-spotlight.desktop" --key "_launch" "Alt+Space,none,Spotlight Search"
  kwriteconfig6 --file kglobalshortcutsrc --group "tahoe-control-center.desktop" --key "_launch" "Meta+Shift+C,none,Control Center"
fi

fc-cache -f >/dev/null 2>&1 || true

# Configure MacBook-style top menu bar + centered floating Dark Liquid Glass bottom dock + Trash
PLASMA_JS=$(cat <<'JS'
var allPanels = panels();
for (var i = 0; i < allPanels.length; i++) {
    allPanels[i].remove();
}

// Top MacBook menu bar (26px frosted dark glass)
var topBar = new Panel("org.kde.panel");
topBar.location = "top";
topBar.height = 26;
topBar.floating = false;
topBar.lengthMode = "fill";

var launcher = topBar.addWidget("org.kde.plasma.kickoff");
launcher.currentConfigGroup = ["General"];
launcher.writeConfig("icon", "start-here");
launcher.writeConfig("favoritesPortedToKAstats", true);

topBar.addWidget("org.kde.plasma.appmenu");
topBar.addWidget("org.kde.plasma.panelspacer");
topBar.addWidget("org.kde.plasma.systemtray");

var spotBtn = topBar.addWidget("org.kde.plasma.icon");
spotBtn.currentConfigGroup = ["General"];
spotBtn.writeConfig("localPath", "/usr/share/applications/tahoe-spotlight.desktop");

var ccBtn = topBar.addWidget("org.kde.plasma.icon");
ccBtn.currentConfigGroup = ["General"];
ccBtn.writeConfig("localPath", "/usr/share/applications/tahoe-control-center.desktop");

var clock = topBar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "ddd MMM d");
clock.writeConfig("use24hFormat", 0);

// Wide centered floating MacBook Dark Liquid Glass bottom dock + Trash
var dock = new Panel("org.kde.panel");
dock.location = "bottom";
dock.height = 58;
dock.floating = true;
dock.alignment = "center";
dock.lengthMode = "fit";
dock.hiding = "dodgewindows";

var tasks = dock.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:firefox.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:tahoe-journal.desktop",
    "applications:tahoe-shortcuts.desktop",
    "applications:org.kde.gwenview.desktop",
    "applications:org.kde.elisa.desktop",
    "applications:org.kde.kclock.desktop",
    "applications:org.kde.kweather.desktop",
    "applications:org.kde.kcalc.desktop",
    "applications:systemsettings.desktop",
    "applications:tahoe-about.desktop"
]);
tasks.writeConfig("showOnlyCurrentDesktop", false);
tasks.writeConfig("indicateAudioStreams", true);
tasks.writeConfig("groupingStrategy", 1);

dock.addWidget("org.kde.plasma.marginsseparator");
dock.addWidget("org.kde.plasma.trash");

// Apply deep luminous sapphire-blue MacTahoe-Dark 4K wallpaper (v2 look!)
var allDesktops = desktops();
for (var d = 0; d < allDesktops.length; d++) {
    var desk = allDesktops[d];
    desk.wallpaperPlugin = "org.kde.image";
    desk.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desk.writeConfig("Image", "file:///usr/share/wallpapers/MacTahoe-Dark/contents/images/3840x2160.jpeg");
    desk.writeConfig("FillMode", 2);
}
JS
)

"${QDBUS}" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "${PLASMA_JS}" || true
"${QDBUS}" org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true

if [[ "${IS_VM}" -eq 1 || "${IS_SW_RENDER}" -eq 1 ]]; then
  "${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect better_blur_dx >/dev/null 2>&1 || true
  "${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect kwin4_effect_shapecorners >/dev/null 2>&1 || true
  "${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect blur >/dev/null 2>&1 || true
  "${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect contrast >/dev/null 2>&1 || true
else
  "${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect blur >/dev/null 2>&1 || true
  "${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect contrast >/dev/null 2>&1 || true
  "${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect kwin4_effect_shapecorners >/dev/null 2>&1 || true
  "${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect better_blur_dx >/dev/null 2>&1 || true
fi

if command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
  plasma-apply-wallpaperimage /usr/share/wallpapers/MacTahoe-Dark/contents/images/3840x2160.jpeg || true
fi

mkdir -p "$(dirname "${STAMP}")"
date -u +"%Y-%m-%dT%H:%M:%SZ" > "${STAMP}"
