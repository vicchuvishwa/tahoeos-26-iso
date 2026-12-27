#!/usr/bin/env bash
set -euo pipefail

# TahoeOS 26 v2 (macOS Tahoe 26–styled Arch Linux / KDE Plasma 6) ISO builder
# Includes compiled Better Blur DX (Liquid Glass refraction) + KDE-Rounded-Corners (squircle + specular rim),
# fixed Kvantum directory layout & translucency, Fontconfig + Inter/JetBrains Mono typography,
# locale setup, VirtualBox guest utilities, and adaptive VM performance tuning.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="${WORK_DIR:-/tmp/tahoe-archiso-work}"
PROFILE_DIR="${PROFILE_DIR:-/tmp/tahoe-archiso-profile}"
OUT_DIR="${OUT_DIR:-${ROOT_DIR}/out}"
SRC_CACHE="${SRC_CACHE:-/tmp/tahoe-theme-src}"
BUILD_DATE="$(date +%Y.%m.%d)"

if [[ "${EUID}" -ne 0 ]]; then
  echo "ERROR: Run build.sh as root (required by mkarchiso)." >&2
  exit 1
fi

echo "==> Installing build & KWin plugin compile dependencies on builder host..."
pacman -Sy --needed --noconfirm \
  archiso git sassc imagemagick curl rsync bc gtk-update-icon-cache openssl sudo \
  glib2-devel libxml2 \
  cmake ninja extra-cmake-modules gcc make pkgconf \
  kwin kdecoration libepoxy libx11 libxcb vulkan-headers \
  kconfig kconfigwidgets kcoreaddons ki18n kcmutils kwidgetsaddons kwindowsystem kcolorscheme \
  qt6-base qt6-declarative qt6-tools

echo "==> Builder KWin version: $(pacman -Q kwin)"

echo "==> Preparing clean Archiso profile from releng..."
rm -rf "${PROFILE_DIR}" "${WORK_DIR}"
mkdir -p "${OUT_DIR}" "${SRC_CACHE}"
cp -r /usr/share/archiso/configs/releng "${PROFILE_DIR}"

AIROOTFS="${PROFILE_DIR}/airootfs"

echo "==> Configuring profiledef.sh for TahoeOS 26..."
sed -i \
  -e 's/^iso_name=.*/iso_name="tahoeos-26"/' \
  -e 's/^iso_label=.*/iso_label="TAHOEOS_26"/' \
  -e 's/^iso_publisher=.*/iso_publisher="TahoeOS Project"/' \
  -e 's/^iso_application=.*/iso_application="TahoeOS 26 Live\/Install Media"/' \
  -e "s/^iso_version=.*/iso_version=\"${BUILD_DATE}\"/" \
  "${PROFILE_DIR}/profiledef.sh"

# Compact xz compression for smaller, faster-downloading VirtualBox ISO
if grep -q '^airootfs_image_tool_options=' "${PROFILE_DIR}/profiledef.sh"; then
  sed -i "s/^airootfs_image_tool_options=.*/airootfs_image_tool_options=('-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M')/" "${PROFILE_DIR}/profiledef.sh"
else
  echo "airootfs_image_tool_options=('-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M')" >> "${PROFILE_DIR}/profiledef.sh"
fi

cat >> "${PROFILE_DIR}/profiledef.sh" <<'EOF'

# TahoeOS 26 extra permissions
file_permissions+=(
  ["/etc/sudoers.d/tahoe"]="0:0:440"
  ["/etc/shadow"]="0:0:400"
  ["/etc/gshadow"]="0:0:400"
  ["/usr/local/bin/tahoe-first-run.sh"]="0:0:755"
  ["/usr/local/bin/tahoe-appearance-mode"]="0:0:755"
  ["/usr/local/bin/tahoe-control-center"]="0:0:755"
  ["/usr/local/bin/tahoe-spotlight"]="0:0:755"
  ["/usr/local/bin/tahoe-widgets"]="0:0:755"
  ["/usr/local/bin/tahoe-journal"]="0:0:755"
  ["/usr/local/bin/tahoe-shortcuts"]="0:0:755"
  ["/usr/local/bin/tahoe-about"]="0:0:755"
  ["/usr/local/bin/tahoe-folder-style"]="0:0:755"
  ["/etc/skel/.config/plasma-workspace/env/tahoe.sh"]="0:0:755"
)
EOF

echo "==> Merging verified TahoeOS 26 v2 packages and trimming unused releng bloat..."
cat "${ROOT_DIR}/packages.x86_64.extra" >> "${PROFILE_DIR}/packages.x86_64"
# Remove conflicting headless VBox package and unused server/accessibility bloat for faster VirtualBox boot
sed -i -E '/^(virtualbox-guest-utils-nox|grml-zsh-config|clonezilla|cloud-init|brltty|espeakup|irssi|lynx|lftp|mc|nmap|tcpdump|testdisk|partclone|partimage|fsarchiver|darkhttpd|rxvt-unicode-terminfo|kitty-terminfo|ghostty-terminfo|foot-terminfo|kmscon-terminfo|livecd-sounds)$/d' "${PROFILE_DIR}/packages.x86_64"
awk 'NF && $1 !~ /^#/ && !seen[$0]++' "${PROFILE_DIR}/packages.x86_64" > "${PROFILE_DIR}/packages.x86_64.tmp"
mv "${PROFILE_DIR}/packages.x86_64.tmp" "${PROFILE_DIR}/packages.x86_64"

echo "==> Copying TahoeOS v2 overlay files into airootfs..."
cp -a "${ROOT_DIR}/overlay/." "${AIROOTFS}/"

clone_or_pull() {
  local repo_url="$1"
  local dest="$2"
  if [[ -d "${dest}/.git" ]]; then
    git -C "${dest}" pull --ff-only || true
  else
    git clone --depth=1 "${repo_url}" "${dest}"
  fi
}

echo "==> Fetching KWin Liquid Glass plugins and MacTahoe themes..."
clone_or_pull "https://github.com/xarblu/kwin-effects-better-blur-dx.git" "${SRC_CACHE}/better-blur-dx"
clone_or_pull "https://github.com/matinlotfali/KDE-Rounded-Corners.git"    "${SRC_CACHE}/rounded-corners"
clone_or_pull "https://github.com/vinceliuice/MacTahoe-kde.git"            "${SRC_CACHE}/MacTahoe-kde"
clone_or_pull "https://github.com/vinceliuice/MacTahoe-icon-theme.git"     "${SRC_CACHE}/MacTahoe-icon-theme"
clone_or_pull "https://github.com/vinceliuice/MacTahoe-gtk-theme.git"      "${SRC_CACHE}/MacTahoe-gtk-theme"

echo "==> Compiling Better Blur DX (Liquid Glass refraction + force blur) for KWin 6..."
cmake -B "${SRC_CACHE}/better-blur-dx/build" -S "${SRC_CACHE}/better-blur-dx" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr
cmake --build "${SRC_CACHE}/better-blur-dx/build" --parallel
DESTDIR="${AIROOTFS}" cmake --install "${SRC_CACHE}/better-blur-dx/build"

echo "==> Compiling KDE-Rounded-Corners (Apple squircle corners + specular Liquid Glass rim) for KWin 6..."
cmake -B "${SRC_CACHE}/rounded-corners/build" -S "${SRC_CACHE}/rounded-corners" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr
cmake --build "${SRC_CACHE}/rounded-corners/build" --parallel
DESTDIR="${AIROOTFS}" cmake --install "${SRC_CACHE}/rounded-corners/build"

echo "==> Verifying compiled KWin effect plugins exist inside airootfs..."
find "${AIROOTFS}/usr/lib" -maxdepth 6 \( -name "*better_blur_dx*" -o -name "*shapecorners*" \) -print

echo "==> Installing MacTahoe KDE theme assets with fixed Kvantum layout & translucency..."
KDE_SRC="${SRC_CACHE}/MacTahoe-kde"
mkdir -p \
  "${AIROOTFS}/usr/share/color-schemes" \
  "${AIROOTFS}/usr/share/plasma/desktoptheme" \
  "${AIROOTFS}/usr/share/plasma/layout-templates" \
  "${AIROOTFS}/usr/share/plasma/look-and-feel" \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoe" \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoeDark" \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoeLight" \
  "${AIROOTFS}/usr/share/wallpapers" \
  "${AIROOTFS}/usr/share/aurorae/themes" \
  "${AIROOTFS}/usr/share/sddm/themes" \
  "${AIROOTFS}/usr/share/icons" \
  "${AIROOTFS}/usr/share/themes"

# Install original Kvantum folder plus proper standalone MacTahoeDark/MacTahoeLight directories
# so kvantum.kvconfig (theme=MacTahoeDark) actually loads instead of falling back to default!
cp -r "${KDE_SRC}/Kvantum/MacTahoe/." "${AIROOTFS}/usr/share/Kvantum/MacTahoe/"
cp -f "${KDE_SRC}/Kvantum/MacTahoe/MacTahoeDark.kvconfig" "${AIROOTFS}/usr/share/Kvantum/MacTahoeDark/MacTahoeDark.kvconfig"
cp -f "${KDE_SRC}/Kvantum/MacTahoe/MacTahoeDark.svg"      "${AIROOTFS}/usr/share/Kvantum/MacTahoeDark/MacTahoeDark.svg"
cp -f "${KDE_SRC}/Kvantum/MacTahoe/MacTahoe.kvconfig"     "${AIROOTFS}/usr/share/Kvantum/MacTahoeLight/MacTahoeLight.kvconfig"
cp -f "${KDE_SRC}/Kvantum/MacTahoe/MacTahoe.svg"          "${AIROOTFS}/usr/share/Kvantum/MacTahoeLight/MacTahoeLight.svg"

# Enable genuine frosted window/menu translucency and fix upstream MacTahoe.kvconfig bugs!
for kv in \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoe/MacTahoeDark.kvconfig" \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoeDark/MacTahoeDark.kvconfig" \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoe/MacTahoe.kvconfig" \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoeLight/MacTahoeLight.kvconfig"; do
  sed -i \
    -e 's/^reduce_window_opacity=.*/reduce_window_opacity=18/' \
    -e 's/^reduce_menu_opacity=.*/reduce_menu_opacity=28/' \
    -e 's/^translucent_windows=.*/translucent_windows=true/' \
    -e 's/^blurring=.*/blurring=true/' \
    -e 's/^popup_blurring=.*/popup_blurring=true/' \
    -e 's/^menu_blur_radius=.*/menu_blur_radius=12/' \
    -e 's/^tooltip_blur_radius=.*/tooltip_blur_radius=10/' \
    -e 's/#fffff74/#ffffff74/g' \
    -e 's/opaque=kate,kwrite,/opaque=/' \
    "${kv}"
done
# Light theme should NOT force dark_titlebar=true!
for kv_light in \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoe/MacTahoe.kvconfig" \
  "${AIROOTFS}/usr/share/Kvantum/MacTahoeLight/MacTahoeLight.kvconfig"; do
  sed -i 's/^dark_titlebar=.*/dark_titlebar=false/' "${kv_light}"
done

cp -r "${KDE_SRC}/plasma/layout-templates/org.github.desktop.MacOS"* "${AIROOTFS}/usr/share/plasma/layout-templates/"
cp -r "${KDE_SRC}/wallpapers/MacTahoe" "${AIROOTFS}/usr/share/wallpapers/"

for variant in Light Dark; do
  cp -f "${KDE_SRC}/color-schemes/MacTahoe${variant}.colors" "${AIROOTFS}/usr/share/color-schemes/"
  cp -r "${KDE_SRC}/plasma/desktoptheme/MacTahoe-${variant}" "${AIROOTFS}/usr/share/plasma/desktoptheme/"
  if [[ -d "${KDE_SRC}/plasma/desktoptheme/icons" ]]; then
    cp -r "${KDE_SRC}/plasma/desktoptheme/icons" "${AIROOTFS}/usr/share/plasma/desktoptheme/MacTahoe-${variant}/"
  fi

  # Enable plasma ContrastEffect for luminous glass depth on top bar & dock
  P_RC="${AIROOTFS}/usr/share/plasma/desktoptheme/MacTahoe-${variant}/plasmarc"
  if [[ -f "${P_RC}" ]]; then
    if [[ "${variant}" == "Light" ]]; then
      sed -i \
        -e 's/^enabled=false$/enabled=true/' \
        -e 's/^contrast=.*/contrast=0.14/' \
        -e 's/^intensity=.*/intensity=1.22/' \
        -e 's/^saturation=.*/saturation=1.45/' \
        "${P_RC}"
    else
      sed -i \
        -e 's/^enabled=false$/enabled=true/' \
        -e 's/^contrast=.*/contrast=0.22/' \
        -e 's/^saturation=.*/saturation=1.55/' \
        "${P_RC}"
    fi
  fi

  cp -r "${KDE_SRC}/plasma/look-and-feel/com.github.vinceliuice.MacTahoe-${variant}" "${AIROOTFS}/usr/share/plasma/look-and-feel/"
  # Fix upstream look-and-feel cursorTheme typo ('MacTahoe-dark' -> 'MacTahoe-cursors')
  LNF_DEF="${AIROOTFS}/usr/share/plasma/look-and-feel/com.github.vinceliuice.MacTahoe-${variant}/contents/defaults"
  if [[ -f "${LNF_DEF}" ]]; then
    sed -i \
      -e 's/^cursorTheme=MacTahoe-dark$/cursorTheme=MacTahoe-cursors/' \
      -e 's/^ButtonsOnLeft=.*/ButtonsOnLeft=XIA/' \
      -e 's/^BorderSize=.*/BorderSize=None/' \
      "${LNF_DEF}"
  fi

  cp -r "${KDE_SRC}/wallpapers/MacTahoe-${variant}" "${AIROOTFS}/usr/share/wallpapers/"

  # Aurorae window decorations with blur enabled on translucent titlebars
  for scale in "" "-1.25x" "-1.5x"; do
    a_dir="${AIROOTFS}/usr/share/aurorae/themes/MacTahoe-${variant}${scale}"
    mkdir -p "${a_dir}"
    cp -r "${KDE_SRC}/aurorae/MacTahoe-${variant}${scale}"/*.svg "${a_dir}/"
    cp -f "${KDE_SRC}/aurorae/${variant}rc" "${a_dir}/MacTahoe-${variant}${scale}rc"
    if grep -q '^Blur=' "${a_dir}/MacTahoe-${variant}${scale}rc"; then
      sed -i 's/^Blur=.*/Blur=true/' "${a_dir}/MacTahoe-${variant}${scale}rc"
    else
      sed -i '/^\[General\]/a Blur=true' "${a_dir}/MacTahoe-${variant}${scale}rc"
    fi
    if [[ "${variant}" == "Light" ]]; then
      sed -i \
        -e 's/^UseTextShadow=.*/UseTextShadow=false/' \
        -e 's/^ActiveTextColor=.*/ActiveTextColor=25,30,42/' \
        -e 's/^InactiveTextColor=.*/InactiveTextColor=115,125,140/' \
        "${a_dir}/MacTahoe-${variant}${scale}rc"
    fi
    cp -r "${KDE_SRC}/aurorae/icons-${variant}"/*.svg "${a_dir}/"
    cp -f "${KDE_SRC}/aurorae/metadata.desktop" "${KDE_SRC}/aurorae/metadata.json" "${a_dir}/"
    sed -i "s/theme_name/MacTahoe-${variant}${scale}/g" "${a_dir}/metadata.desktop" "${a_dir}/metadata.json"
    sed -i 's/"X-KDE-PluginInfo-blur":[[:space:]]*false/"X-KDE-PluginInfo-blur": true/g' "${a_dir}/metadata.json"
  done

  # SDDM 6.0 login theme
  s_dir="${AIROOTFS}/usr/share/sddm/themes/MacTahoe-${variant}"
  rm -rf "${s_dir}"
  cp -r "${KDE_SRC}/sddm/MacTahoe-6.0" "${s_dir}"
  cp -f "${KDE_SRC}/sddm/images/Background-${variant}.jpeg" "${s_dir}/Background.jpeg"
  cp -f "${KDE_SRC}/sddm/images/Preview-${variant}.jpeg" "${s_dir}/Preview.jpeg"
  sed -i "/Name=/s/MacTahoe/MacTahoe-${variant}/" "${s_dir}/metadata.desktop"
  sed -i "/Theme-Id=/s/MacTahoe/MacTahoe-${variant}/" "${s_dir}/metadata.desktop"
  sed -i "s/MacTahoe/MacTahoe-${variant}/g" "${s_dir}/Main.qml"
done

echo "==> Installing MacTahoe icon theme (default + Tahoe tint variants) and cursors into airootfs..."
"${SRC_CACHE}/MacTahoe-icon-theme/install.sh" -d "${AIROOTFS}/usr/share/icons" -t default purple red orange yellow green grey
"${SRC_CACHE}/MacTahoe-icon-theme/cursors/install.sh" || true
if [[ -d /usr/share/icons/MacTahoe-cursors ]]; then
  cp -a /usr/share/icons/MacTahoe-cursors "${AIROOTFS}/usr/share/icons/"
fi
if [[ -d /usr/share/icons/MacTahoe-dark-cursors ]]; then
  cp -a /usr/share/icons/MacTahoe-dark-cursors "${AIROOTFS}/usr/share/icons/"
fi

echo "==> Installing MacTahoe GTK theme (dark + light, blur variant) into airootfs..."
sed -i 's/setterm -cursor/true # setterm -cursor/g' "${SRC_CACHE}/MacTahoe-gtk-theme/libs/lib-core.sh"
USER=root SUDO_USER=root HOME=/root "${SRC_CACHE}/MacTahoe-gtk-theme/install.sh" -d "${AIROOTFS}/usr/share/themes" -b --silent-mode

# Populate Libadwaita / GTK-4.0 Dark CSS directly into /etc/skel/.config/gtk-4.0/ so GTK4 apps match Dark Liquid Glass (v2 look)
if [[ -d "${AIROOTFS}/usr/share/themes/MacTahoe-Dark/gtk-4.0" ]]; then
  mkdir -p "${AIROOTFS}/etc/skel/.config/gtk-4.0"
  cp -rf "${AIROOTFS}/usr/share/themes/MacTahoe-Dark/gtk-4.0/assets" "${AIROOTFS}/etc/skel/.config/gtk-4.0/" || true
  cp -f "${AIROOTFS}/usr/share/themes/MacTahoe-Dark/gtk-4.0/gtk.css" "${AIROOTFS}/etc/skel/.config/gtk-4.0/" || true
  cp -f "${AIROOTFS}/usr/share/themes/MacTahoe-Dark/gtk-4.0/gtk-dark.css" "${AIROOTFS}/etc/skel/.config/gtk-4.0/" || true
fi

# Install Safari-style MacTahoe Firefox theme into default user profile
echo "==> Installing Tahoe Safari-style Firefox theme into /etc/skel/.mozilla/firefox/..."
FF_PROF="${AIROOTFS}/etc/skel/.mozilla/firefox/tahoe.default-release"
mkdir -p "${FF_PROF}/chrome"
if [[ -d "${SRC_CACHE}/MacTahoe-gtk-theme/other/firefox" ]]; then
  cp -rf "${SRC_CACHE}/MacTahoe-gtk-theme/other/firefox/." "${FF_PROF}/chrome/"
fi
cat > "${AIROOTFS}/etc/skel/.mozilla/firefox/profiles.ini" <<'FFINI'
[General]
StartWithLastProfile=1
Version=2

[Profile0]
Name=default-release
IsRelative=1
Path=tahoe.default-release
Default=1
FFINI
cat > "${FF_PROF}/user.js" <<'FFJS'
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("layers.acceleration.force-enabled", true);
user_pref("svg.context-properties.content.enabled", true);
user_pref("browser.tabs.inTitlebar", 1);
user_pref("browser.theme.content-theme", 0);
user_pref("browser.theme.toolbar-theme", 0);
user_pref("font.name.sans-serif.x-western", "Inter");
user_pref("font.name.monospace.x-western", "JetBrainsMono Nerd Font");
user_pref("browser.uidensity", 1);
FFJS

# Free source cache before mkarchiso to preserve runner disk space
rm -rf "${SRC_CACHE}"

echo "==> Configuring live user 'tahoe' (password: tahoe, auto-login enabled)..."
if [[ -f "${AIROOTFS}/etc/group" ]]; then
  grep -q '^tahoe:' "${AIROOTFS}/etc/group" || echo 'tahoe:x:1000:' >> "${AIROOTFS}/etc/group"
  grep -q '^wheel:' "${AIROOTFS}/etc/group" || echo 'wheel:x:998:' >> "${AIROOTFS}/etc/group"
else
  echo 'root:x:0:root' > "${AIROOTFS}/etc/group"
  echo 'wheel:x:998:' >> "${AIROOTFS}/etc/group"
  echo 'tahoe:x:1000:' >> "${AIROOTFS}/etc/group"
fi

if [[ -f "${AIROOTFS}/etc/passwd" ]]; then
  grep -q '^tahoe:' "${AIROOTFS}/etc/passwd" || echo 'tahoe:x:1000:1000:TahoeOS Live User:/home/tahoe:/usr/bin/zsh' >> "${AIROOTFS}/etc/passwd"
else
  echo 'root:x:0:0:root:/root:/usr/bin/bash' > "${AIROOTFS}/etc/passwd"
  echo 'tahoe:x:1000:1000:TahoeOS Live User:/home/tahoe:/usr/bin/zsh' >> "${AIROOTFS}/etc/passwd"
fi

TAHOE_HASH="$(openssl passwd -6 tahoe)"
if [[ -f "${AIROOTFS}/etc/shadow" ]]; then
  grep -q '^tahoe:' "${AIROOTFS}/etc/shadow" || echo "tahoe:${TAHOE_HASH}:19723:0:99999:7:::" >> "${AIROOTFS}/etc/shadow"
else
  echo 'root::14871::::::' > "${AIROOTFS}/etc/shadow"
  echo "tahoe:${TAHOE_HASH}:19723:0:99999:7:::" >> "${AIROOTFS}/etc/shadow"
fi

awk -F: 'BEGIN{OFS=":"} $1=="wheel"{
  n=split($4,a,","); out=""; found=0;
  for(i=1;i<=n;i++){ if(a[i]=="") continue; if(a[i]=="tahoe") found=1; out=(out==""?a[i]:out","a[i]); }
  if(!found) out=(out==""?"tahoe":out",tahoe");
  $4=out;
} {print}' "${AIROOTFS}/etc/group" > "${AIROOTFS}/etc/group.tmp"
mv "${AIROOTFS}/etc/group.tmp" "${AIROOTFS}/etc/group"

# Pre-seed /home/tahoe from /etc/skel
chmod +x "${AIROOTFS}/etc/skel/.config/plasma-workspace/env/tahoe.sh" || true
mkdir -p "${AIROOTFS}/home/tahoe"
cp -a "${AIROOTFS}/etc/skel/." "${AIROOTFS}/home/tahoe/"
chown -R 1000:1000 "${AIROOTFS}/home/tahoe"

echo "==> Enabling graphical boot, locale generation, SDDM, NetworkManager, Bluetooth, and VirtualBox Guest Utils..."
rm -f "${AIROOTFS}/etc/systemd/system/getty@tty1.service.d/autologin.conf"
mkdir -p \
  "${AIROOTFS}/etc/systemd/system/multi-user.target.wants" \
  "${AIROOTFS}/etc/systemd/system/bluetooth.target.wants"
ln -sf /usr/lib/systemd/system/graphical.target "${AIROOTFS}/etc/systemd/system/default.target"
ln -sf /usr/lib/systemd/system/sddm.service "${AIROOTFS}/etc/systemd/system/display-manager.service"
ln -sf /usr/lib/systemd/system/NetworkManager.service "${AIROOTFS}/etc/systemd/system/multi-user.target.wants/NetworkManager.service"
ln -sf /usr/lib/systemd/system/bluetooth.service "${AIROOTFS}/etc/systemd/system/bluetooth.target.wants/bluetooth.service"
ln -sf /usr/lib/systemd/system/vboxservice.service "${AIROOTFS}/etc/systemd/system/multi-user.target.wants/vboxservice.service"
if [[ -f "${AIROOTFS}/etc/systemd/system/tahoe-locale.service" ]]; then
  ln -sf /etc/systemd/system/tahoe-locale.service "${AIROOTFS}/etc/systemd/system/multi-user.target.wants/tahoe-locale.service"
fi

echo "==> Updating boot menu labels for TahoeOS 26..."
if [[ -f "${PROFILE_DIR}/efiboot/loader/entries/01-archiso-x86_64-linux.conf" ]]; then
  sed -i 's/title   .*/title   TahoeOS 26 Live (x86_64, UEFI)/' "${PROFILE_DIR}/efiboot/loader/entries/01-archiso-x86_64-linux.conf"
fi
if [[ -f "${PROFILE_DIR}/syslinux/archiso_sys-linux.cfg" ]]; then
  sed -i 's/MENU LABEL .*/MENU LABEL TahoeOS 26 Live (x86_64, BIOS)/' "${PROFILE_DIR}/syslinux/archiso_sys-linux.cfg"
fi

echo "==> Running mkarchiso to build bootable ISO..."
df -h || true
mkarchiso -v -w "${WORK_DIR}" -o "${OUT_DIR}" "${PROFILE_DIR}"

echo "==> Cleaning work directory..."
rm -rf "${WORK_DIR}" "${PROFILE_DIR}"

echo "==> Build complete! Output ISO(s):"
ls -lh "${OUT_DIR}"/*.iso
sha256sum "${OUT_DIR}"/*.iso | tee "${OUT_DIR}/SHA256SUMS"
