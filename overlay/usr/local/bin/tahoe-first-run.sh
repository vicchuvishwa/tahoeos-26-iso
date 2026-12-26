#!/usr/bin/env bash
set -euo pipefail

STAMP="${HOME}/.config/.tahoe-26-initialized"
if [[ -f "${STAMP}" ]]; then
  exit 0
fi

# Wait briefly for plasmashell D-Bus service on first login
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

# Apply MacTahoe-Dark Look and Feel if available
if command -v plasma-apply-lookandfeel >/dev/null 2>&1; then
  plasma-apply-lookandfeel -a com.github.vinceliuice.MacTahoe-Dark || true
fi

# Re-assert KWin Tahoe settings (left traffic-light buttons, blur, magic lamp)
if command -v kwriteconfig6 >/dev/null 2>&1; then
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "XIA"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library "org.kde.kwin.aurorae"
  kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "__aurorae__svg__MacTahoe-Dark"
  kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key contrastEnabled true
  kwriteconfig6 --file kwinrc --group Plugins --key magiclampEnabled true
  kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength 13
  kwriteconfig6 --file kwinrc --group Effect-blur --key NoiseStrength 3
  kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle "kvantum-dark"
  kwriteconfig6 --file kdeglobals --group Icons --key Theme "MacTahoe-dark"
  kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme "MacTahoe-cursors"
  kwriteconfig6 --file krunnerrc --group General --key FreeFloating true
fi

# Configure top global menu bar, floating centered bottom dock, and MacTahoe-Dark wallpaper
PLASMA_JS=$(cat <<'JS'
var allPanels = panels();
for (var i = 0; i < allPanels.length; i++) {
    allPanels[i].remove();
}

// Top macOS-style menu bar
var topBar = new Panel("org.kde.panel");
topBar.location = "top";
topBar.height = 28;
topBar.floating = false;
topBar.lengthMode = "fill";

var launcher = topBar.addWidget("org.kde.plasma.kickoff");
launcher.currentConfigGroup = ["General"];
launcher.writeConfig("icon", "start-here-kde-symbolic");

topBar.addWidget("org.kde.plasma.appmenu");
topBar.addWidget("org.kde.plasma.panelspacer");
topBar.addWidget("org.kde.plasma.systemtray");
topBar.addWidget("org.kde.milou");

var clock = topBar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "ddd d MMM");

// Bottom floating Liquid Glass dock
var dock = new Panel("org.kde.panel");
dock.location = "bottom";
dock.height = 60;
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

# Apply wallpaper directly as well if plasma-apply-wallpaperimage exists
if command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
  plasma-apply-wallpaperimage /usr/share/wallpapers/MacTahoe-Dark/contents/images/3840x2160.jpeg || true
fi

mkdir -p "$(dirname "${STAMP}")"
date -u +"%Y-%m-%dT%H:%M:%SZ" > "${STAMP}"
