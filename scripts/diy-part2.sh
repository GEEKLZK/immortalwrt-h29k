#!/usr/bin/env bash
#
# diy-part2.sh -- 生成 .config 并做最终裁剪/增强
#
set -euo pipefail

REPO="${REPO:-$(pwd)/..}"

echo "==> 写入种子配置"
cp -v "$REPO/configs/h29k.config" .config
make defconfig

echo "==> 校验目标设备确实被注册"
if ! grep -q '^CONFIG_TARGET_rockchip_armv8_DEVICE_hinlink_h29k=y' .config; then
  echo "!! hinlink_h29k 未被识别，armv8.mk 注入失败，终止" >&2
  exit 1
fi

echo "==> 追加常用选项"
cat >> .config <<'EOF'
CONFIG_PACKAGE_luci=y
CONFIG_PACKAGE_luci-ssl=y
CONFIG_PACKAGE_luci-ssl-openssl=y
CONFIG_PACKAGE_luci-app-firewall=y
CONFIG_PACKAGE_luci-app-opkg=y
CONFIG_PACKAGE_luci-mod-dashboard=y
CONFIG_PACKAGE_kmod-usb-net-qmi-wwan=y
CONFIG_PACKAGE_kmod-usb-serial-option=y
CONFIG_PACKAGE_kmod-usb-serial-qualcomm=y
CONFIG_PACKAGE_kmod-usb-acm=y
CONFIG_PACKAGE_kmod-usb-storage=y
CONFIG_PACKAGE_kmod-fs-ext4=y
CONFIG_PACKAGE_kmod-fs-f2fs=y
CONFIG_PACKAGE_block-mount=y
CONFIG_PACKAGE_usbutils=y
CONFIG_PACKAGE_htop=y
CONFIG_PACKAGE_curl=y
CONFIG_PACKAGE_wpad-openssl=y
EOF

make defconfig

echo "==> 最终配置摘要"
grep -E 'CONFIG_TARGET_(rockchip|rockchip_armv8)|hinlink|aic8800' .config || true
