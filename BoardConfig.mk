DEVICE_PATH := device/oplus/ossi

# ---- 架构（SM8475 / taro，arm64）----
TARGET_COPY_OUT_VENDOR := vendor
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := cortex-a76
TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 :=
TARGET_2ND_CPU_VARIANT := generic
TARGET_SUPPORTS_64_BIT_APPS := true

# ---- Boot / recovery 镜像头（实测自官方 recovery.img）----
# ANDROID! magic, header v4, kernel_size=0 (kernel-less), ramdisk=lz4_legacy @0x1000
# header_size=1584, signature_size=4096, os_version=0x180001a5 (2026-05)
BOARD_BOOTIMG_HEADER_VERSION := 4
BOARD_KERNEL_PAGESIZE := 4096
BOARD_RAMDISK_USE_LZ4 := true
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 104857600   # 100 MiB，来自旧 recovery.img 实测
BOARD_FLASH_BLOCK_SIZE := 4096                   # 实测 /sys/block/sd*/queue/logical_block_size
# 不要设置 BOARD_USES_RECOVERY_AS_BOOT_IMAGE / TARGET_PREBUILT_KERNEL
# 内核在 boot + vendor_boot，recovery 只有 ramdisk

# ---- A/B 与动态分区 ----
AB_OTA_UPDATER := true
BOARD_USES_AB_LEGACY_PARTITION_LAYOUT := false
BOARD_USES_VIRTUAL_AB := true                  # lpdump: Header flags: virtual_ab_device

# ---- super / 动态分区（真机 blockdev + lpdump 实测）----
# blockdev --getsize64 /dev/block/by-name/super = 15032385536 (14 GiB)
# lpdump "Block device table: super Size" = 16642998272 (15.5 GiB)，两者不一致，
# 以实际块设备为准；若编译报 super image 过大再换后者。
BOARD_SUPER_PARTITION_SIZE := 15032385536
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_SIZE := 15028191232   # super - 4 MiB metadata
# lpdump group maximum size 原值 = 16638803968（对应 15.5 GiB 那套 metadata）
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := \
    system system_ext product vendor vendor_dlkm odm odm_dlkm \
    my_product my_engineering my_company my_carrier my_region \
    my_heytap my_stock my_preload my_bigball my_manifest
BOARD_SUPER_PARTITION_METADATA_DEVICE := super

AB_OTA_PARTITIONS := \
    xbl_ramdump abl aop aop_config bluetooth boot cpucp devcfg dsp dtbo \
    engineering_cdt featenabler hyp imagefv keymaster modem oplus_sec \
    oplusstanvbk qupfw recovery shrm splash tz uefi uefisecapp vbmeta \
    vbmeta_system vbmeta_vendor vendor_boot xbl xbl_config vendor vendor_dlkm \
    odm odm_dlkm my_product my_engineering my_stock my_company my_carrier \
    my_region my_bigball my_heytap my_preload my_manifest

# ---- 文件系统 ----
BOARD_HAS_LARGE_FILESYSTEM := true
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
TARGET_USERIMAGES_USE_F2FS := true
# vendor/odm 在 super 内是 EROFS，必须只读挂载（YARP apollo 树的 0001 补丁即修此项）

# ---- TWRP / YARP 功能 ----
TW_INCLUDE_CRYPTO := true
TW_INCLUDE_FBE := true
TW_INCLUDE_FASTBOOTD := true
TW_INCLUDE_ADB := true
TW_INCLUDE_MTP := true
TW_INCLUDE_OTG := true
TW_INCLUDE_LPTOOLS := true
TW_INCLUDE_REPACK := true
TW_USE_TOOLBOX := true
TW_NO_EXFAT_FUSE := true
TW_INCLUDE_NANO := true
TW_INCLUDE_BASH := true

# 高通 FBE 解密：vendor TEE（qseecomd + keymaster/gatekeeper）见 NOTES.md
BOARD_USES_QCOM_FBE_DECRYPTION := true
TARGET_PROVIDES_KEYMASTER := true
TARGET_KEYMASTER_WAIT_FOR_QSEE := true
# qcom_decrypt rc 由 recovery/root/init.recovery.qcom.rc 里的 import 引入

# ---- 显示（1240x2772 挖孔屏，参考 TWRPud 实测值）----
TW_THEME := portrait_hdpi
TW_Y_OFFSET := 110
TW_H_OFFSET := 0
TW_DEFAULT_BRIGHTNESS := 2867      # /sys/class/backlight/panel0-backlight/max_brightness=4095
TW_MAX_BRIGHTNESS := 4095
TW_BRIGHTNESS_PATH := /sys/class/backlight/panel0-backlight/brightness
TW_CUSTOM_CPU_TEMP_PATH := /sys/class/thermal/thermal_zone25/temp
TW_NO_SCREEN_BLANK := true
TW_DEFAULT_LANGUAGE := zh_CN
TW_DEFAULT_TIMEZONE := CST-8

# ---- 其它 ----
TW_EXCLUDE_DEFAULT_USB_INIT := true
TW_NO_USB_STORAGE := false
TARGET_USES_MKE2FS := true
ALLOW_MISSING_DEPENDENCIES := true
