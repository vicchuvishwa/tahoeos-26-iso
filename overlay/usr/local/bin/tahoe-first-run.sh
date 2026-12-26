#!/usr/bin/env bash
set -euo pipefail

STAMP="${HOME}/.config/.tahoe-26-v2-initialized"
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

# Detect pure software rendering (e.g., VirtualBox without 3D Acceleration)
# and tune Liquid Glass blur/refraction automatically so the desktop stays fluid instead of lagging.
IS_SW_RENDER=0
if command -v glxinfo >/dev/null 2>&1; then
  GL_INFO="$(glxinfo -B 2>/dev/null || true)"
  if echo "${GL_INFO}" | grep -qiE "llvmpipe|softpipe|Accelerated:[[:space:]]*no"; then
    IS_SW_RENDER=1
  fi
fi

# Re-assert crisp TahoeOS 26 v2 theme settings (MacTahoeDark Kvantum + Inter font + cursors)
if command -v kwriteconfig6 >/dev/null 2>&1; then
  kwriteconfig6 --file kdeglobals --group General --key ColorScheme "MacTahoeDark"
  kwriteconfig6 --file kdeglobals --group General --key font "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
  kwriteconfig6 --file kdeglobals --group General --key fixed "JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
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

  # KWin window controls + Liquid Glass plugins
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "XIA"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSize "None"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSizeAuto "false"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library "org.kde.kwin.aurorae"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "__aurorae__svg__MacTahoe-Dark"
  kwriteconfig6 --file kwinrc --group Compositing --key LatencyPolicy "Low"
  kwriteconfig6 --file kwinrc --group Plugins --key better_blur_dxEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false
  kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled false
  kwriteconfig6 --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key magiclampEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key scaleEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key slideEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key translucencyEnabled true

  if [[ "${IS_SW_RENDER}" -eq 1 ]]; then
    # Smooth frosted glass profile when running on software OpenGL
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key BlurStrength 5
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key NoiseStrength 0
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionStrength 0
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key BlurCacheRateLimit 33
  else
    # Full macOS Tahoe 26 Liquid Glass lens refraction profile
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key BlurStrength 11
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key NoiseStrength 1
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionStrength 16
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionEdgeSize 16
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionCornerRadius 20
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key RefractionRGBFringing 1
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key CornerRadius 20
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key Brightness 104
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key Contrast 104
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key Saturation 142
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key ForceContrastParams true
    kwriteconfig6 --file kwinrc --group Effect-better-blur-dx --key BlurCacheRateLimit 16
  fi
fi

# Refresh font cache cleanly on first run
fc-cache -f >/dev/null 2>&1 || true

# Build crisp macOS Tahoe 26 top menu bar + centered floating bottom dock
PLASMA_JS=$(cat <<'JS'
var allPanels = panels();
for (var i = 0; i < allPanels.length; i++) {
    allPanels[i].remove();
}

// Top macOS Tahoe 26 menu bar (26px, translucent frosted glass)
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
topBar.addWidget("org.kde.milou");

var clock = topBar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "ddd MMM d");
clock.writeConfig("use24hFormat", 0);

// Bottom centered floating Liquid Glass dock
var dock = new Panel("org.kde.panel");
dock.location = "bottom";
dock.height = 56;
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
    "applications:org.kde.kate.desktop",
    "applications:org.kde.gwenview.desktop",
    "applications:systemsettings.desktop"
]);
tasks.writeConfig("showOnlyCurrentDesktop", false);
tasks.writeConfig("indicateAudioStreams", true);
tasks.writeConfig("groupingStrategy", 1);

// Apply MacTahoe-Dark 4K wallpaper on every desktop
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

# Explicitly load Better Blur DX and Rounded Corners if not already active
"${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect blur >/dev/null 2>&1 || true
"${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect contrast >/dev/null 2>&1 || true
"${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect better_blur_dx >/dev/null 2>&1 || true
"${QDBUS}" org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect kwin4_effect_shapecorners >/dev/null 2>&1 || true

if command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
  plasma-apply-wallpaperimage /usr/share/wallpapers/MacTahoe-Dark/contents/images/3840x2160.jpeg || true
fi

mkdir -p "$(dirname "${STAMP}")"
date -u +"%Y-%m-%dT%H:%M:%SZ" > "${STAMP}"
