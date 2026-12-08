# immortalwrt-h29k

HINLINK H29K（RK3528）的 ImmortalWrt 云编译仓库。
上游 ImmortalWrt **没有**这台机器的支持，本仓库通过 `scripts/diy-part1.sh` 在编译前把设备树、设备定义、u-boot 配置和 AIC8800 驱动注入源码树。

## 固件下载

编译好的镜像在 Releases：<https://github.com/GEEKLZK/immortalwrt-h29k/releases/tag/h29k-2026.12.08>

- `immortalwrt-rockchip-armv8-hinlink_h29k-squashfs-sysupgrade.img.gz` —— 推荐（squashfs，可恢复出厂）
- `immortalwrt-rockchip-armv8-hinlink_h29k-ext4-sysupgrade.img.gz` —— ext4 可写根
- `sha256sums.txt`

两个都是**完整启动盘镜像**（idbloader/SPL + U-Boot + boot + rootfs），`rkdeveloptool wl 0` 整盘写入即可。
内核 6.18.66 / musl / gcc 15.3，已内置 `kmod-aic8800-sdio`、`aic8800-sdio-firmware`、`wpad-openssl`、`luci-ssl-openssl`、`dnsmasq-full`、`kmod-usb-net-qmi-wwan`、`kmod-usb-serial-option`、`block-mount`、`kmod-fs-f2fs`。

## 硬件（实测 + 厂商 DTB）

| 项目 | 规格 |
|---|---|
| SoC | Rockchip RK3528，4× Cortex-A53，408MHz–2016MHz |
| 内存 | 4GB（MemTotal 4026412 kB） |
| 存储 | 64GB eMMC `SJ7311`（SDHCI HS200）+ microSD |
| 有线 | 1× GbE，GMAC1 + RTL8211F（RGMII-ID，reset GPIO4_C2） |
| WiFi | AIC8800D80，SDIO0（WL_REG_ON GPIO1_A6 / wake GPIO1_A7），WiFi6 + BT |
| 蜂窝 | M.2 5G 模组（Quectel RM500U-CNV），USB3 host + UART2 |
| 显示 | 172×320 SPI 屏，GC9307 控制器（SPI1，DC GPIO1_B4，6MHz，rotate 270） |
| 触摸 | ChipOne AXS5106，I2C1 0x63（IRQ GPIO4_A2，RST GPIO4_A3） |
| LED | red:modem_4g（GPIO4_C0）、blue:modem_5g（GPIO4_C3）、green:work（GPIO4_B7） |
| 其它 | pwm-fan、tsadc、saradc、rfkill-gpio(modem)、无 HDMI/SATA/PCIe 启用 |

板级标识：`model = "HINLINK H29K Board"`，`compatible = "hinlink,h29k", "rockchip,rk3528"`。

## 仓库结构

```
.github/workflows/build.yml      GitHub Actions 编译流程
scripts/diy-part1.sh             注入 DTS / 设备定义 / u-boot / aic8800 / overlay
scripts/diy-part2.sh             生成 .config（目标 rockchip/armv8 + 设备 hinlink_h29k）
configs/h29k.config              种子配置
target/dts/rk3528-hinlink-h29k.dts   设备树（据厂商 DTB 修正）
package/kernel/aic8800            AIC8800 SDIO WiFi 驱动包（源自 coolsnowwolf/lede）
files/etc/uci-defaults/99-hinlink-h29k  首次启动：hostname、LAN 192.168.21.1、root 密码、5G WAN
```

注入到上游源码的改动：

1. `target/linux/rockchip/files/.../rk3528-hinlink-h29k.dts` — 新设备树
2. `target/linux/rockchip/image/armv8.mk` — 追加 `Device/hinlink_h29k`（`UBOOT_DEVICE_NAME := generic-rk3528`）
3. `package/boot/uboot-rockchip/Makefile` — 追加 `U-Boot/generic-rk3528` 并加入 `UBOOT_TARGETS`
4. `package/kernel/aic8800` — WiFi/BT 驱动
5. `files/` — rootfs overlay

## 怎么编译

1. 把本目录推到 GitHub 仓库（public 或 private 均可，private 需要 Actions 额度）。
2. 仓库 **Settings → Actions → General → Workflow permissions** 选 **Read and write**（失败日志回写要用）。
3. 进入 **Actions → build-immortalwrt-h29k → Run workflow**。
4. 约 1.5–3 小时（首次全量），产物在 run 页面的 **Artifacts**：
   - `immortalwrt-h29k-<run>`：`*.img.gz`（整盘镜像）、`*.manifest`、`sha256sums`
   - `build-log-<run>`：完整编译日志
5. 编译失败时日志尾部会提交到 `build-log/last-fail.md`，直接看这个文件即可。

命令行触发：

```bash
gh workflow run build.yml            # 触发
gh run watch                         # 盯着
gh run download <run-id>             # 拉产物
```

只想排查编译错误时，可在 Run workflow 时把 `keep_aic8800` 关掉（不编译 WiFi 驱动）。

## 刷机

镜像自带 u-boot（`pine64-img` 把 u-boot 写在 0x40 扇区、boot 分区 32MB 对齐），**整盘写入即可**，和原厂的分区布局一致。

产物名形如 `immortalwrt-rockchip-armv8-hinlink_h29k-*-sysupgrade.img.gz`（以 Artifacts 里实际文件为准），**先解压**再写盘：

```bash
gunzip -k immortalwrt-*-hinlink_h29k-*.img.gz
```

### 方式 A：Maskrom + rkdeveloptool（推荐，可救砖）

```bash
# 1. 断电，按住 Maskrom/Recovery 键（或短接 eMMC 数据脚），插 USB-C 到电脑
rkdeveloptool ld                      # 应列出 Maskrom 设备
# 2. 写 loader（RK3528 DDR+SPL，取自 rkbin 或厂商刷机包）
rkdeveloptool db rk3528_spl_loader_v1.10.112.bin
# 3. 整盘写入解压后的 .img
rkdeveloptool wl 0 immortalwrt-*-hinlink_h29k-*.img
rkdeveloptool rd                      # 重启
```

`rk3528_spl_loader_*.bin` 可从 [rockchip rkbin](https://github.com/rockchip-linux/rkbin)（`bin/rk35/rk3528_spl_loader_*.bin`）或厂商刷机包取。

### 方式 B：在原厂系统里 sysupgrade（不拆机，但有限制）

目标已带 `boot-part` 特性，sysupgrade 会同时更新 p1（kernel.img + boot.scr）和 p2（rootfs）。但从**厂商固件**升级时平台校验可能直接拒绝，需要 `-F`：

```bash
sysupgrade -F -n /tmp/immortalwrt-*-hinlink_h29k-*.img.gz
```

注意：厂商镜像的 boot.scr 用 `root=PARTUUID=5452574f-02` 定位根分区，而我们生成的镜像重写了分区表。**如果 sysupgrade 后起不来，就以 Maskrom 整盘刷写为准**（串口 `ttyS0 1500000` 可看启动日志）。

### 备份

刷机前建议先备份：`dd if=/dev/mmcblk0 of=/mnt/data/emmc-backup.img bs=4M`（至少备份前 32MB 与 p1），出问题可用 Maskrom 恢复。

## 默认凭据

- 地址：`http://192.168.21.1`（LAN 静态，与原来一致）
- 用户：`root`
- 密码：`password`（首次启动由 uci-defaults 写入，登录后请立刻改）

## 已知问题 / 后续

- **LCD 与触摸暂不可用**：内核里没有 GC9307 fbtft 驱动，也没有 AXS5106 触摸驱动；DTS 里节点已按厂商参数写好，等驱动移植后即可点亮。
- **AIC8800 驱动**：来自 LEDE 的 `radxa-pkg/aic8800`（锁定 2026-03-30 提交），首次编译若在 6.18 内核上报错，可先用 `keep_aic8800=false` 出可用镜像，再单独修驱动。
- **风扇**：厂商用 pwm-fan 控制，本 DTS 只使能了 pwm5，未建模热区联动；若风扇不转需要补 thermal cooling map。
- **5G 模组**：镜像只装了 QMI/option 相关内核模块，拨号（QMI/MBIM）需在 LuCI 里配，或后续加 `qmi`/`modemmanager` 包。
