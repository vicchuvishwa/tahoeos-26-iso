#!/bin/sh
# Session-scoped environment variables (loaded by Plasma, NOT SDDM greeter)
export QT_QPA_PLATFORMTHEME=kde
export GTK_USE_PORTAL=1
export KDE_NO_GLOBAL_MENU=0
export XCURSOR_THEME=MacTahoe-cursors
export XCURSOR_SIZE=24

# Prevent invisible cursor & DRM black screens under VirtualBox / VM hypervisors
if command -v systemd-detect-virt >/dev/null 2>&1; then
  VIRT="$(systemd-detect-virt 2>/dev/null || echo none)"
  case "${VIRT}" in
    oracle|vmware|qemu|kvm|virtualbox)
      export KWIN_FORCE_SW_CURSOR=1
      export KWIN_DRM_NO_AMS=1
      export KWIN_DRM_USE_MODIFIERS=0
      ;;
  esac
fi
