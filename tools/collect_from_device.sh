#!/system/bin/sh
# ============================================================
# YARP/ossi 适配资料采集脚本（只读，不写任何分区、不解锁、不刷机）
# 用法：Termux 里执行
#   su -c 'sh /sdcard/Download/yarp_collect_from_device.sh'
# 或先 su 再 sh 本文件
# 产出：/sdcard/Download/yarp_ossi_blobs.tar.gz + 终端里一段摘要
# 把 tar 包发我、把摘要贴回来即可，vendor.img 不用再给
# ============================================================

[ "$(id -u)" = "0" ] || { echo "!! 需要 root：请用 su -c 'sh 本文件' 执行"; exit 1; }

BASE=/sdcard/Download/yarp_ossi
OUT=$BASE/recovery/root
INFO=$BASE/info
rm -rf "$BASE"
mkdir -p "$OUT/vendor/bin/hw" "$OUT/vendor/lib64" "$OUT/vendor/etc/vintf/manifest" \
         "$OUT/vendor/etc/init" "$OUT/system/lib64" "$INFO"

log() { echo "[*] $*"; }

# ---------- 1. 设备与分区实测信息 ----------
log "采集设备/分区信息"
{
  echo "===== 属性 ====="
  for p in ro.vendor.build.fingerprint ro.build.version.security_patch \
           ro.build.version.release ro.build.version.sdk ro.product.first_api_level \
           ro.boot.slot_suffix ro.boot.dynamic_partitions ro.boot.bootdevice \
           ro.boot.usbcontroller ro.hardware androidboot.hardware; do
    echo "$p=$(getprop "$p")"
  done
  echo
  echo "===== by-name ====="
  ls -l /dev/block/by-name/ 2>/dev/null
  echo
  echo "===== /proc/partitions ====="
  cat /proc/partitions 2>/dev/null
  echo
  echo "===== super 分区字节数 (BOARD_SUPER_PARTITION_SIZE) ====="
  blockdev --getsize64 /dev/block/by-name/super 2>/dev/null || echo "blockdev 失败"
  echo
  echo "===== 逻辑块大小 (BOARD_FLASH_BLOCK_SIZE 参考) ====="
  blockdev --getss /dev/block/by-name/recovery_a 2>/dev/null || echo "blockdev 失败"
  for f in /sys/block/sd*/queue/logical_block_size; do echo "$f=$(cat "$f" 2>/dev/null)"; done
  echo
  echo "===== lpdump (BOARD_OPLUS_DYNAMIC_PARTITIONS_SIZE / group) ====="
  if command -v lpdump >/dev/null 2>&1; then
    lpdump 2>&1
  elif [ -x /system/bin/lpdump ]; then
    /system/bin/lpdump 2>&1
  else
    echo "本系统无 lpdump 命令；super 大小可用上面的 blockdev 值"
    echo "若需 group size，重启到 fastbootd 后: fastboot getvar all / lpdump"
  fi
  echo
  echo "===== bootconfig ====="
  cat /proc/bootconfig 2>/dev/null || echo "无 /proc/bootconfig"
  echo
  echo "===== cmdline ====="
  cat /proc/cmdline 2>/dev/null
} > "$INFO/info.txt" 2>&1

# ---------- 2. 抽取 TEE / 解密服务 ----------
log "抽取 /vendor/bin 下的 qseecom / keymaster / keymint / gatekeeper 服务"
find /vendor/bin -maxdepth 2 -type f 2>/dev/null \
  | grep -iE 'qseecom|keymaster|keymint|gatekeeper|spdaemon|spcom|tee|vold' \
  | while IFS= read -r f; do
      rel=${f#/vendor/}
      mkdir -p "$OUT/vendor/$(dirname "$rel")"
      cp -f "$f" "$OUT/vendor/$rel" 2>/dev/null || true
      echo "  bin: $rel"
    done

log "抽取关键字库与 vintf/rc/avb pubkey"
find /vendor/lib64 /vendor/lib -maxdepth 1 -type f 2>/dev/null \
  | grep -iE 'qseecom|QSEEComAPI|drmfs|keymaster|keymint|gatekeeper|spcom|spl|icu|hidl|ion|dmabufheap|netutils' \
  | while IFS= read -r f; do
      cp -f "$f" "$OUT/vendor/lib64/$(basename "$f")" 2>/dev/null || true
      echo "  lib: $(basename "$f")"
    done
find /vendor/etc/vintf/manifest -type f 2>/dev/null \
  | grep -iE 'keymaster|keymint|gatekeeper|qsee|tee' \
  | while IFS= read -r f; do
      cp -f "$f" "$OUT/vendor/etc/vintf/manifest/" 2>/dev/null || true
      echo "  vintf: $(basename "$f")"
    done
find /vendor/etc/init -type f 2>/dev/null \
  | grep -iE 'keymaster|keymint|gatekeeper|qseecom' \
  | while IFS= read -r f; do
      cp -f "$f" "$OUT/vendor/etc/init/" 2>/dev/null || true
    done
for f in /vendor/etc/oplus_avb.pubkey /vendor/etc/avb/pubkey; do
  [ -f "$f" ] && cp -f "$f" "$OUT/vendor/etc/" 2>/dev/null || true
done

# ---------- 3. 自动补齐 NEEDED 依赖（两轮） ----------
# ELF 的 .dynamic 里库名是明文，用 grep -a 抽出，不依赖 readelf
SEARCH="/vendor/lib64 /vendor/lib /system/lib64 /system/lib"
for d in $(find /apex -maxdepth 2 -type d -name lib64 2>/dev/null); do SEARCH="$SEARCH $d"; done
# 加上 vndk apex 下的 lib64 深层目录
for d in $(find /apex -maxdepth 4 -type d -name 'lib64' 2>/dev/null); do SEARCH="$SEARCH $d"; done

copy_needed() {
  src="$1"
  grep -a -o -E '(lib|android\.hardware)[A-Za-z0-9_.+@-]*\.so' "$src" 2>/dev/null | sort -u \
    | while IFS= read -r n; do
        [ -f "$OUT/vendor/lib64/$n" ] && continue
        [ -f "$OUT/system/lib64/$n" ] && continue
        for d in $SEARCH; do
          if [ -f "$d/$n" ]; then
            cp -f "$d/$n" "$OUT/vendor/lib64/$n" 2>/dev/null || true
            # 官方 recovery 把 QSEEComAPI 等放在 system/lib64，同时留一份
            case "$n" in
              libQSEEComAPI.so|libdrmfs.so|libkeymasterdeviceutils.so|libkeymasterprovision.so|libandroidicu.so)
                cp -f "$d/$n" "$OUT/system/lib64/$n" 2>/dev/null || true ;;
            esac
            echo "  dep: $n  <- $d"
            break
          fi
        done
      done
}

log "扫描 ELF NEEDED 依赖（第 1 轮）"
for f in $(find "$OUT/vendor" -type f 2>/dev/null); do copy_needed "$f"; done
log "扫描 ELF NEEDED 依赖（第 2 轮）"
for f in $(find "$OUT/vendor/lib64" -type f 2>/dev/null); do copy_needed "$f"; done

# ---------- 4. 文件清单与打包 ----------
find "$OUT" -type f -exec ls -l {} \; > "$INFO/blobs_filelist.txt" 2>/dev/null
echo "===== 抽到的 blobs =====" >> "$INFO/info.txt"
cat "$INFO/blobs_filelist.txt" >> "$INFO/info.txt"

cd "$BASE" || exit 1
if tar -czf /sdcard/Download/yarp_ossi_blobs.tar.gz recovery info 2>/dev/null; then
  :
else
  tar -cf /sdcard/Download/yarp_ossi_blobs.tar recovery info 2>/dev/null || true
  gzip -f /sdcard/Download/yarp_ossi_blobs.tar 2>/dev/null || true
fi

echo
echo "================ 摘要（把这段贴回来）================"
grep -A30 '===== 属性 =====' "$INFO/info.txt" | head -14
echo
grep -A6 '===== super 分区字节数' "$INFO/info.txt"
echo
grep -A5 '===== 逻辑块大小' "$INFO/info.txt"
echo
echo "抽到 blob 文件数: $(find "$OUT" -type f | wc -l)"
echo "TEE 服务命中:"
find "$OUT/vendor/bin" -type f 2>/dev/null | sed 's|^|  |'
echo
echo "================ 交付 ================"
echo "把 /sdcard/Download/yarp_ossi_blobs.tar.gz 发我"
echo "（约 $(du -h /sdcard/Download/yarp_ossi_blobs.tar.gz 2>/dev/null | cut -f1)），vendor.img 不用再给"
echo "脚本全程只读，未修改任何分区。"
