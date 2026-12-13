# OnePlus Ace 2 / 11R — YARP 适配实测笔记

## 0. ⚠️ 两套固件版本不一致（v2 更新，先看这节）

| | 之前给的 `recovery.img`/`vendor_boot.img` | 手机当前系统（本次采集） |
|---|---|---|
| fingerprint | `oplus/ossi/ossi:12/SKQ1.221119.001/1778600406164` | `OnePlus/PHK110/OP5913L1:17/CP2A.260605.016/...` |
| Android / SDK | 12 / 32 | **17 / 37** |
| first_api_level | 31 | **36** |
| security_patch | 2026-05-01 | **2026-11-01** |

**分区大小完全一致**（recovery_a=100 MiB、vendor_boot_a=192 MiB、super=14 GiB），
说明是同一机型的旧固件镜像 + 已升级到 Android 17 的手机。

处理原则：**分区布局/fstab/header/显示参数沿用旧镜像实测（同机型不变），
但版本属性与解密 blobs 一律以当前 Android 17 系统为准**——因为 /data 的
FBE/metadata 密钥是当前 ROM 生成的，keymaster blob 版本跟随当前 TEE。
本树已按当前系统改：`first_api_level=36`、SDK 37、fingerprint、`ro.product.device=OP5913L1`，
blobs 也全部来自当前系统。

> 如果你其实是要给**旧 Android 12 系统**做 recovery，把 device.mk / system.prop
> 的版本属性改回 31/32、`oplus/ossi/ossi:12/...`，并重新抽旧系统的 blobs。

## 0.1 本次实测（Termux su 采集）

| 项 | 值 |
|---|---|
| super 分区 | `blockdev --getsize64` = **15032385536** (14 GiB)；`/proc/partitions sda6` = 14680064 KB 复核一致 |
| lpdump metadata | `Block device table: super Size = 16642998272` (15.5 GiB)、group `qti_dynamic_partitions_a` max = 16638803968 —— **与实际块设备不一致**，已按 14 GiB 为准 |
| 逻辑块大小 | 4096（sd*~sdf 一致） |
| recovery 分区 | sde28 = 102400 KB = **104857600**，与旧镜像一致 |
| vendor_boot 分区 | sde24 = 196608 KB = 201326592，与旧镜像一致 |
| 动态分区 | 17 个，group **`qti_dynamic_partitions`**（不是 oplus_*），`Header flags: virtual_ab_device` |
| bootconfig | `boot_devices=soc/1d84000.ufshc`, `prjname=22803`, `fstab_suffix=default`, `verifiedbootstate=orange`, `slot_suffix=_a` |
| 屏幕 | cmdline `...oplus22803_nt37705_1240_2772_dsc_cmd`，1240×2772，与 TW_Y_OFFSET=110 相符 |
| 抽到 blobs | **155 个**，含 qseecomd、keymaster@4.0/4.1、keymint、gatekeeper@1.0、qseecom@1.0、qteeconnector@1.0 及 140 个 vendor/lib64 库、5 个 service rc、`oplus_avb.pubkey`、keymint vintf manifest |

下方第 1–7 节为旧镜像解包记录，作为**分区布局依据**保留；涉及版本数字的地方
以第 0 节为准。

---

数据全部来自你上传的 `recovery.img`(100 MiB) 与 `vendor_boot.img`(192 MiB)，
解包方式：boot header v4 → lz4_legacy ramdisk → cpio(newc)。

## 1. 镜像实测

| 项 | 值 |
|---|---|
| recovery magic / header | `ANDROID!` / v4, header_size=1584 |
| kernel_size | **0**（kernel-less，内核在 boot + vendor_boot） |
| ramdisk | lz4_legacy @0x1000, 39,082,948 B → 解出 70 MiB cpio / 508 文件 |
| signature_size | 4096 |
| os_version | 0x180001a5 → security_patch 2026-05 |
| recovery 分区 | **104,857,600 B (100 MiB)**，镜像被 pad 到分区大小 |
| vendor_boot | `VNDRBOOT` v4, 4096 页；vendor ramdisk 22,775,612 B(lz4)→72 MiB cpio/497 文件；dtb @0x15ba000；bootconfig @0x171a000 |
| bootconfig | `androidboot.hardware=qcom`, `androidboot.memcg=1`, `androidboot.usbcontroller=a600000.dwc3` |
| vendor ramdisk | `first_stage_ramdisk/fstab.qcom` + 461 个 `.ko` + 3 个 GSI avbpubkey |

## 2. 板级名是 `ossi`，不是 `udon`

`prop.default` 与 `system/build.prop`：
```
ro.product.system.device=ossi
ro.vendor.build.fingerprint=oplus/ossi/ossi:12/SKQ1.221119.001/1778600406164:user/release-keys
ro.build.version.sdk=32 / ro.product.first_api_level=31 / ro.boot.dynamic_partitions=true
```
`udon` 是 CPH2487(11R) 的市场/内部代号，XDA 的 TWRPud 用它做 device check 名；
当前 Android 17 ROM 的板级名是 `OP5913L1` / 型号 `PHK110`。
本树 `PRODUCT_DEVICE := ossi` 只作为编译产物名（稳定 out 路径），
`system.prop` 的 `ro.product.device` 已按当前 ROM 填 `OP5913L1`。
**如果刷机 zip 报 device assert 失败**，改 `system.prop` 的这一行为
`udon` / `PHK110` / `CPH2487` 后重编即可（不要动 PRODUCT_DEVICE）。

## 3. 加密（决定解密能否成功）

`etc/recovery.fstab` 的 userdata 行：
```
f2fs ... inlinecrypt ...
fileencryption=aes-256-xts:aes-256-cts:v2+inlinecrypt_optimized+wrappedkey_v0
keydirectory=/metadata/vold/metadata_encryption
metadata_encryption=aes-256-xts:wrappedkey_v0
sysfs_path=/sys/devices/platform/soc/1d84000.ufshc
```
- **FBE v2 + metadata wrappedkey_v0 + UFS inline crypto**
- YARP 默认 `product.first_api_level=10000` 会让 vold 选错 dm-default-key 格式，
  对硬件包裹的 keymaster blob 报 `Invalid keysize`。本树在 device.mk/system.prop
  里显式写当前 ROM 的 `ro.product.first_api_level=36`（旧镜像是 31），这是解密的关键开关。
- 恢复侧有 `sbin/vendor/etc/vintf/manifest/android.hardware.security.keymint-service-qti.xml`，
  说明用 QTI **KeyMint**（同时兼容 keymaster 4.1 路径）。

## 4. 解密（已完成 + 剩下的一步）

`recovery/root/vendor/` 已装好 155 个当前系统的 blobs：
`vendor/bin/qseecomd`、`vendor/bin/hw/` 下 7 个服务（gatekeeper@1.0、
keymaster@4.0/4.0-strongbox/4.1、keymint、qseecom@1.0、qteeconnector@1.0）、
140 个 `vendor/lib64` 库（含 `libQSEEComAPI.so`、`libdrmfs.so`、`libqtikeymaster4.so`、
`libqtikeymint.so`、`libspcom.so`）、5 个 `vendor/etc/init/*.rc`、
`oplus_avb.pubkey`、keymint vintf manifest。

`init.recovery.qcom.rc` 已 import 这些 rc 并补 `start gatekeeper-1-0`，
`BoardConfig.mk` 有 `BOARD_USES_QCOM_FBE_DECRYPTION` / `TARGET_KEYMASTER_WAIT_FOR_QSEE`，
`device.mk` 有 `qcom_decrypt` / `qcom_decrypt_fbe`。

**还差一步**：`prepdecrypt` 与 `/init.recovery.qcom_decrypt.rc` 由
`android_device_qcom_twrp-common` 提供。workflow 的 `QCOM_COMMON_TREE_URL`
默认会 clone 并合并它的 `recovery/root/`；本地编译需自己 clone 到源码树，
或把该 rc 与 prepdecrypt.sh 放进 `recovery/root/` 后取消
`init.recovery.qcom.rc` 末尾那行 import 的注释。缺它的话 TEE 会起来但
vold 不一定触发解密。

其它已校准项：`BOARD_SUPER_PARTITION_SIZE`、`BOARD_QTI_DYNAMIC_PARTITIONS_SIZE`、
`BOARD_FLASH_BLOCK_SIZE` 均已填实测值；显示偏移 `TW_Y_OFFSET=110`、
亮度 2867/4095 来自 TWRPud 实测，可再微调。

## 5. 分区要点

- 10 个 `my_*` 逻辑分区（my_product / my_engineering / my_company / my_carrier /
  my_region / my_heytap / my_stock / my_preload / my_bigball / my_manifest），
  first_stage fstab 里用 `/vendor/etc/oplus_avb.pubkey` 做 AVB 校验，recovery fstab 带 nofail
- `/cache` 实际指向 `/dev/block/by-name/oplusreserve2`
- `metadata` ext4、formattable；`/data` f2fs
- `AB_OTA_PARTITIONS` 已按 prop.default 完整抄进 BoardConfig

## 6. 编译

```bash
repo init --depth=1 -u https://github.com/TWRP-Test/platform_manifest_twrp_aosp.git -b twrp-16.0
repo sync -c --no-tags --no-clone-bundle -j$(nproc)
# 把本目录放到 device/oplus/ossi
export ALLOW_MISSING_DEPENDENCIES=true
source build/envsetup.sh
lunch twrp_ossi-bp2a-eng
mka recoveryimage
# out/target/product/ossi/recovery.img
```
或直接跑仓库里的 `.github/workflows/build.yml`（默认值已按本树填好）。

## 7. 刷入红线（udon 专属）

```bash
adb reboot bootloader
fastboot getvar current-slot      # 必须 a
fastboot flash recovery_a recovery.img
fastboot reboot recovery
```
- **禁止 `fastboot boot`**（kernel-less 镜像必然 bootloop）
- 禁止刷 vbmeta / boot / vendor_boot / dtbo / super / modem / persist / devinfo
- 禁止 `fastboot flashing lock`
- 刷前备份 stock `recovery_a` 与 EFS；首次进入输锁屏 PIN 解密
- 不要 `format /data` 去"修"解密
- 官方全量包会覆盖 recovery，刷完需重刷本镜像
