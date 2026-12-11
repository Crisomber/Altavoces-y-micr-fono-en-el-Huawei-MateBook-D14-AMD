#!/bin/bash
# Removes the DKMS module and lets DKMS restore the stock in-tree
# kernel modules it archived at install time.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run this with sudo: sudo ./uninstall.sh"
  exit 1
fi

PKG_NAME="acp3x-nbm-wxx9"
PKG_VER="1.0"

dkms remove -m "$PKG_NAME" -v "$PKG_VER" --all || true
rm -rf "/usr/src/$PKG_NAME-$PKG_VER"
depmod -a

echo "Removed. Reboot to go back to the stock kernel audio modules:"
echo "  sudo reboot"
