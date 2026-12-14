#!/bin/sh
# ===== 自动注入：部署 Intel iHD VAAPI 驱动 =====
PKG_DIR="/var/packages/Jellyfin/target"
DRI_DIR="/usr/lib/x86_64-linux-gnu/dri"
LIB_DIR="/usr/lib/x86_64-linux-gnu"

if [ -d "${PKG_DIR}/bin/ihd" ]; then
    mkdir -p "${DRI_DIR}"
    cp -f "${PKG_DIR}/bin/ihd/"*.so* "${DRI_DIR}/" 2>/dev/null || true
    cp -f "${PKG_DIR}/bin/ihd/libva"*.so* "${LIB_DIR}/" 2>/dev/null || true
    chmod 755 "${DRI_DIR}/iHD_drv_video.so" 2>/dev/null || true
    ldconfig 2>/dev/null || true
    echo "iHD driver deployed to ${DRI_DIR}"
fi
