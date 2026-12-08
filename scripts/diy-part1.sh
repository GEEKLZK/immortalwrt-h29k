#!/usr/bin/env bash
#
# diy-part1.sh -- 在 ImmortalWrt 源码树里注入 HINLINK H29K (RK3528) 支持
# 由 .github/workflows/build.yml 在 openwrt/ 目录内调用，环境变量 REPO 指向本仓库根目录。
#
set -euo pipefail

REPO="${REPO:-$(pwd)/..}"
FILES_DTS="target/linux/rockchip/files/arch/arm64/boot/dts/rockchip"
IMAGE_MK="target/linux/rockchip/image/armv8.mk"
UBOOT_MK="package/boot/uboot-rockchip/Makefile"

echo "==> [1/5] 安装设备树 rk3528-hinlink-h29k.dts"
mkdir -p "$FILES_DTS"
cp -v "$REPO/target/dts/rk3528-hinlink-h29k.dts" "$FILES_DTS/rk3528-hinlink-h29k.dts"

echo "==> [2/5] 在 $IMAGE_MK 注册 hinlink_h29k 设备"
if grep -q "Device/hinlink_h29k" "$IMAGE_MK"; then
  echo "    already present, skip"
else
  cat >> "$IMAGE_MK" <<'EOF'

define Device/hinlink_h29k
  $(Device/rk3528)
  DEVICE_VENDOR := HINLINK
  DEVICE_MODEL := H29K
  DEVICE_DTS := rk3528-hinlink-h29k
  UBOOT_DEVICE_NAME := generic-rk3528
  DEVICE_PACKAGES := kmod-aic8800-sdio kmod-usb-net-qmi-wwan kmod-usb-serial-option \
	kmod-usb-serial-qualcomm usbutils
endef
TARGET_DEVICES += hinlink_h29k
EOF
  echo "    appended"
fi

echo "==> [3/5] 在 u-boot 包里注册 generic-rk3528"
if grep -q "U-Boot/generic-rk3528" "$UBOOT_MK"; then
  echo "    already present, skip"
else
  python3 - "$UBOOT_MK" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
anchor = 'define U-Boot/mangopi-m28c-rk3528'
assert anchor in s, 'anchor for U-Boot define not found'
block = (
    'define U-Boot/generic-rk3528\n'
    '  $(U-Boot/rk3528/Default)\n'
    '  NAME:=Generic RK3528\n'
    '  BUILD_DEVICES:= hinlink_h29k\n'
    'endef\n\n'
)
s = s.replace(anchor, block + anchor, 1)
tgt = '  mangopi-m28c-rk3528 \\\n'
assert tgt in s, 'anchor for UBOOT_TARGETS not found'
s = s.replace(tgt, '  generic-rk3528 \\\n' + tgt, 1)
open(p, 'w', encoding='utf-8').write(s)
print('    u-boot Makefile patched')
PY
fi

echo "==> [4/5] 安装 AIC8800 SDIO WiFi 驱动包"
mkdir -p package/kernel/aic8800
cp -rv "$REPO/package/kernel/aic8800/." package/kernel/aic8800/

echo "==> [5/5] 安装自定义 overlay (root 密码 / 默认网络 / hostname)"
mkdir -p files
cp -rv "$REPO/files/." files/

echo "==> 注入完成，检查关键文件："
ls -l "$FILES_DTS/rk3528-hinlink-h29k.dts"
grep -n "hinlink_h29k" "$IMAGE_MK"
grep -n "generic-rk3528" "$UBOOT_MK"
