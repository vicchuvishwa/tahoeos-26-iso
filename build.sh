#!/usr/bin/env bash
set -euo pipefail

# TahoeOS 26 (macOS Tahoe 26–styled Arch Linux) ISO builder
# Must be run as root inside Arch Linux (or archlinux:latest container with --privileged).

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

echo "==> Installing required build tools on builder host..."
pacman -Sy --needed --noconfirm archiso git sassc imagemagick curl rsync bc gtk-update-icon-cache openssl sudo glib2-devel libxml2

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

# Use compact xz compression for smaller, faster-downloading VirtualBox ISO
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
)
EOF

echo "==> Merging verified TahoeOS 26 packages into packages.x86_64..."
cat "${ROOT_DIR}/packages.x86_64.extra" >> "${PROFILE_DIR}/packages.x86_64"
# Replace releng's headless virtualbox-guest-utils-nox with full GUI virtualbox-guest-utils
sed -i '/^virtualbox-guest-utils-nox$/d' "${PROFILE_DIR}/packages.x86_64"
# Remove comments/blanks and deduplicate while keeping readable ordering
awk 'NF && $1 !~ /^#/ && !seen[$0]++' "${PROFILE_DIR}/packages.x86_64" > "${PROFILE_DIR}/packages.x86_64.tmp"
mv "${PROFILE_DIR}/packages.x86_64.tmp" "${PROFILE_DIR}/packages.x86_64"

echo "==> Copying TahoeOS overlay files into airootfs..."
cp -a "${ROOT_DIR}/overlay/." "${AIROOTFS}/"

echo "==> Fetching MacTahoe KDE, Icon/Cursor, and GTK themes..."
clone_or_pull() {
  local repo_url="$1"
  local dest="$2"
  if [[ -d "${dest}/.git" ]]; then
    git -C "${dest}" pull --ff-only || true
  else
    git clone --depth=1 "${repo_url}" "${dest}"
  fi
}

clone_or_pull "https://github.com/vinceliuice/MacTahoe-kde.git"        "${SRC_CACHE}/MacTahoe-kde"
clone_or_pull "https://github.com/vinceliuice/MacTahoe-icon-theme.git" "${SRC_CACHE}/MacTahoe-icon-theme"
clone_or_pull "https://github.com/vinceliuice/MacTahoe-gtk-theme.git"  "${SRC_CACHE}/MacTahoe-gtk-theme"

echo "==> Installing MacTahoe KDE theme assets into airootfs (avoiding host pollution)..."
KDE_SRC="${SRC_CACHE}/MacTahoe-kde"
mkdir -p \
  "${AIROOTFS}/usr/share/color-schemes" \
  "${AIROOTFS}/usr/share/plasma/desktoptheme" \
  "${AIROOTFS}/usr/share/plasma/layout-templates" \
  "${AIROOTFS}/usr/share/plasma/look-and-feel" \
  "${AIROOTFS}/usr/share/Kvantum" \
  "${AIROOTFS}/usr/share/wallpapers" \
  "${AIROOTFS}/usr/share/aurorae/themes" \
  "${AIROOTFS}/usr/share/sddm/themes" \
  "${AIROOTFS}/usr/share/icons" \
  "${AIROOTFS}/usr/share/themes"

cp -r "${KDE_SRC}/Kvantum/MacTahoe" "${AIROOTFS}/usr/share/Kvantum/"
cp -r "${KDE_SRC}/plasma/layout-templates/org.github.desktop.MacOS"* "${AIROOTFS}/usr/share/plasma/layout-templates/"
cp -r "${KDE_SRC}/wallpapers/MacTahoe" "${AIROOTFS}/usr/share/wallpapers/"

for variant in Light Dark; do
  cp -f "${KDE_SRC}/color-schemes/MacTahoe${variant}.colors" "${AIROOTFS}/usr/share/color-schemes/"
  cp -r "${KDE_SRC}/plasma/desktoptheme/MacTahoe-${variant}" "${AIROOTFS}/usr/share/plasma/desktoptheme/"
  if [[ -d "${KDE_SRC}/plasma/desktoptheme/icons" ]]; then
    cp -r "${KDE_SRC}/plasma/desktoptheme/icons" "${AIROOTFS}/usr/share/plasma/desktoptheme/MacTahoe-${variant}/"
  fi
  cp -r "${KDE_SRC}/plasma/look-and-feel/com.github.vinceliuice.MacTahoe-${variant}" "${AIROOTFS}/usr/share/plasma/look-and-feel/"
  cp -r "${KDE_SRC}/wallpapers/MacTahoe-${variant}" "${AIROOTFS}/usr/share/wallpapers/"

  # Aurorae window decorations (base, 1.25x, 1.5x)
  for scale in "" "-1.25x" "-1.5x"; do
    a_dir="${AIROOTFS}/usr/share/aurorae/themes/MacTahoe-${variant}${scale}"
    mkdir -p "${a_dir}"
    cp -r "${KDE_SRC}/aurorae/MacTahoe-${variant}${scale}"/*.svg "${a_dir}/"
    cp -f "${KDE_SRC}/aurorae/${variant}rc" "${a_dir}/MacTahoe-${variant}${scale}rc"
    cp -r "${KDE_SRC}/aurorae/icons-${variant}"/*.svg "${a_dir}/"
    cp -f "${KDE_SRC}/aurorae/metadata.desktop" "${KDE_SRC}/aurorae/metadata.json" "${a_dir}/"
    sed -i "s/theme_name/MacTahoe-${variant}${scale}/g" "${a_dir}/metadata.desktop" "${a_dir}/metadata.json"
  done

  # SDDM 6.0 login theme (matches upstream sddm/install.sh naming: MacTahoe-Light / MacTahoe-Dark)
  s_dir="${AIROOTFS}/usr/share/sddm/themes/MacTahoe-${variant}"
  rm -rf "${s_dir}"
  cp -r "${KDE_SRC}/sddm/MacTahoe-6.0" "${s_dir}"
  cp -f "${KDE_SRC}/sddm/images/Background-${variant}.jpeg" "${s_dir}/Background.jpeg"
  cp -f "${KDE_SRC}/sddm/images/Preview-${variant}.jpeg" "${s_dir}/Preview.jpeg"
  sed -i "/Name=/s/MacTahoe/MacTahoe-${variant}/" "${s_dir}/metadata.desktop"
  sed -i "/Theme-Id=/s/MacTahoe/MacTahoe-${variant}/" "${s_dir}/metadata.desktop"
  sed -i "s/MacTahoe/MacTahoe-${variant}/g" "${s_dir}/Main.qml"
done

echo "==> Installing MacTahoe icon theme and cursors into airootfs..."
"${SRC_CACHE}/MacTahoe-icon-theme/install.sh" -d "${AIROOTFS}/usr/share/icons"
"${SRC_CACHE}/MacTahoe-icon-theme/cursors/install.sh" || true
# Copy installed cursors if upstream script ignored destination (it writes to /usr/share/icons as root)
if [[ -d /usr/share/icons/MacTahoe-cursors ]]; then
  cp -a /usr/share/icons/MacTahoe-cursors "${AIROOTFS}/usr/share/icons/"
fi
if [[ -d /usr/share/icons/MacTahoe-dark-cursors ]]; then
  cp -a /usr/share/icons/MacTahoe-dark-cursors "${AIROOTFS}/usr/share/icons/"
fi

echo "==> Installing MacTahoe GTK theme (dark + light, blur variant) into airootfs..."
sed -i 's/setterm -cursor/true # setterm -cursor/g' "${SRC_CACHE}/MacTahoe-gtk-theme/libs/lib-core.sh"
USER=root SUDO_USER=root HOME=/root "${SRC_CACHE}/MacTahoe-gtk-theme/install.sh" -d "${AIROOTFS}/usr/share/themes" -b --silent-mode

# Free source cache before mkarchiso to preserve runner disk space
rm -rf "${SRC_CACHE}"

echo "==> Configuring live user 'tahoe' (password: tahoe, auto-login enabled)..."
# Append user/group entries cleanly without clobbering archiso defaults
if [[ -f "${AIROOTFS}/etc/group" ]]; then
  grep -q '^tahoe:' "${AIROOTFS}/etc/group" || echo 'tahoe:x:1000:' >> "${AIROOTFS}/etc/group"
  grep -q '^wheel:' "${AIROOTFS}/etc/group" || echo 'wheel:x:998:' >> "${AIROOTFS}/etc/group"
else
  echo 'root:x:0:root' > "${AIROOTFS}/etc/group"
  echo 'wheel:x:998:' >> "${AIROOTFS}/etc/group"
  echo 'tahoe:x:1000:' >> "${AIROOTFS}/etc/group"
fi

if [[ -f "${AIROOTFS}/etc/passwd" ]]; then
  grep -q '^tahoe:' "${AIROOTFS}/etc/passwd" || echo 'tahoe:x:1000:1000:TahoeOS Live User:/home/tahoe:/bin/bash' >> "${AIROOTFS}/etc/passwd"
else
  echo 'root:x:0:0:root:/root:/usr/bin/bash' > "${AIROOTFS}/etc/passwd"
  echo 'tahoe:x:1000:1000:TahoeOS Live User:/home/tahoe:/bin/bash' >> "${AIROOTFS}/etc/passwd"
fi

TAHOE_HASH="$(openssl passwd -6 tahoe)"
if [[ -f "${AIROOTFS}/etc/shadow" ]]; then
  grep -q '^tahoe:' "${AIROOTFS}/etc/shadow" || echo "tahoe:${TAHOE_HASH}:19723:0:99999:7:::" >> "${AIROOTFS}/etc/shadow"
else
  echo 'root::14871::::::' > "${AIROOTFS}/etc/shadow"
  echo "tahoe:${TAHOE_HASH}:19723:0:99999:7:::" >> "${AIROOTFS}/etc/shadow"
fi

# Add 'tahoe' to 'wheel' safely without stray commas
awk -F: 'BEGIN{OFS=":"} $1=="wheel"{
  n=split($4,a,","); out=""; found=0;
  for(i=1;i<=n;i++){ if(a[i]=="") continue; if(a[i]=="tahoe") found=1; out=(out==""?a[i]:out","a[i]); }
  if(!found) out=(out==""?"tahoe":out",tahoe");
  $4=out;
} {print}' "${AIROOTFS}/etc/group" > "${AIROOTFS}/etc/group.tmp"
mv "${AIROOTFS}/etc/group.tmp" "${AIROOTFS}/etc/group"

# Pre-seed /home/tahoe from /etc/skel (owned by 1000:1000 via archiso user or chown)
mkdir -p "${AIROOTFS}/home/tahoe"
cp -a "${AIROOTFS}/etc/skel/." "${AIROOTFS}/home/tahoe/"
chown -R 1000:1000 "${AIROOTFS}/home/tahoe"

echo "==> Enabling graphical boot, SDDM, NetworkManager, Bluetooth, and VirtualBox Guest Utils..."
# Remove releng root tty1 autologin so SDDM owns the primary VT cleanly
rm -f "${AIROOTFS}/etc/systemd/system/getty@tty1.service.d/autologin.conf"
mkdir -p \
  "${AIROOTFS}/etc/systemd/system/multi-user.target.wants" \
  "${AIROOTFS}/etc/systemd/system/bluetooth.target.wants"
ln -sf /usr/lib/systemd/system/graphical.target "${AIROOTFS}/etc/systemd/system/default.target"
ln -sf /usr/lib/systemd/system/sddm.service "${AIROOTFS}/etc/systemd/system/display-manager.service"
ln -sf /usr/lib/systemd/system/NetworkManager.service "${AIROOTFS}/etc/systemd/system/multi-user.target.wants/NetworkManager.service"
ln -sf /usr/lib/systemd/system/bluetooth.service "${AIROOTFS}/etc/systemd/system/bluetooth.target.wants/bluetooth.service"
ln -sf /usr/lib/systemd/system/vboxservice.service "${AIROOTFS}/etc/systemd/system/multi-user.target.wants/vboxservice.service"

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
