#!/bin/bash
# Installs this DKMS module for the running kernel.
# Does not overwrite any stock kernel file: the patched modules are
# installed under /lib/modules/<kernel>/updates/dkms/, a path Linux
# loads with priority over the in-tree ones, which are left untouched
# (and automatically restored by DKMS if you uninstall).
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run this with sudo: sudo ./install.sh"
  exit 1
fi

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KVER="$(uname -r)"
PKG_NAME="acp3x-nbm-wxx9"
PKG_VER="1.0"

echo "== Kernel: $KVER =="

if [ ! -e "/lib/modules/$KVER/build" ]; then
  echo ""
  echo "No kernel headers found for $KVER (/lib/modules/$KVER/build is missing)."
  echo "Install the headers package that matches your running kernel first, e.g.:"
  echo "  Debian/Ubuntu/Kali: sudo apt install linux-headers-$KVER"
  echo "                      (if that exact version is not in your repo anymore,"
  echo "                       grab the .deb directly from your distro's package pool)"
  echo "  Arch/Manjaro:       sudo pacman -S linux-headers   (or linux-lts-headers, etc.)"
  echo "  Fedora:             sudo dnf install kernel-devel-\$(uname -r)"
  exit 1
fi

if ! command -v dkms >/dev/null 2>&1; then
  echo "== Installing dkms =="
  if command -v apt-get >/dev/null 2>&1; then
    apt-get install -y dkms
  elif command -v pacman >/dev/null 2>&1; then
    pacman -S --needed --noconfirm dkms
  elif command -v dnf >/dev/null 2>&1; then
    dnf install -y dkms
  else
    echo "Could not find apt/pacman/dnf. Install 'dkms' manually and re-run this script."
    exit 1
  fi
fi

echo "== Copying module source to /usr/src/$PKG_NAME-$PKG_VER =="
rm -rf "/usr/src/$PKG_NAME-$PKG_VER"
mkdir -p "/usr/src/$PKG_NAME-$PKG_VER"
cp -r "$HERE/module/." "/usr/src/$PKG_NAME-$PKG_VER/"
cp "$HERE/dkms.conf" "/usr/src/$PKG_NAME-$PKG_VER/dkms.conf"

echo "== dkms add/build/install =="
dkms add -m "$PKG_NAME" -v "$PKG_VER" 2>&1 || true
dkms build -m "$PKG_NAME" -v "$PKG_VER" -k "$KVER"
dkms install -m "$PKG_NAME" -v "$PKG_VER" -k "$KVER" --force

depmod -a "$KVER"

echo ""
dkms status "$PKG_NAME"
echo ""
echo "Done. Reboot for the ACP PCI driver to re-probe with the updated DMI table:"
echo "  sudo reboot"
