#!/usr/bin/env bash
# 从运行中的 OnePlus Ace 2 / 11R 抽取 vendor TEE 解密 blobs
# 用法: adb 已连好、已 root 或至少能读 /vendor，然后 bash tools/extract_blobs.sh
set -euo pipefail
OUT="$(cd "$(dirname "$0")/.." && pwd)/recovery/root/vendor"
mkdir -p "$OUT"/{bin,bin/hw,lib64,lib64/hw,etc/vintf/manifest,etc/init}

BINS=(
  qseecomd
  android.hardware.keymaster@4.1-service-qti
  android.hardware.security.keymint-service-qti
  android.hardware.gatekeeper@1.0-service-qti
  hw/android.hardware.keymaster@4.1-service-qti
  hw/android.hardware.security.keymint-service-qti
  hw/android.hardware.gatekeeper@1.0-service-qti
)
LIBS=(
  libQSEEComAPI.so libdrmfs.so libkeymasterdeviceutils.so libkeymasterprovision.so
  libkeymaster4_1.so libgatekeeper.so android.hardware.gatekeeper@1.0-impl-qti.so
  android.hardware.keymaster@4.1-impl-qti.so libspcom.so libspl.so
)

echo "==> 枚举 vendor/bin 中的解密服务"
adb shell 'ls /vendor/bin /vendor/bin/hw 2>/dev/null | grep -iE "qsee|keymaster|keymint|gatekeeper|spdaemon"' || true

for b in "${BINS[@]}"; do
  adb pull "/vendor/bin/$b" "$OUT/bin/$b" 2>/dev/null || true
done
for l in "${LIBS[@]}"; do
  adb pull "/vendor/lib64/$l" "$OUT/lib64/$l" 2>/dev/null || true
done
adb pull /vendor/etc/vintf/manifest/android.hardware.security.keymint-service-qti.xml \
  "$OUT/etc/vintf/manifest/" 2>/dev/null || true
adb pull /vendor/etc/vintf/manifest/android.hardware.keymaster@4.1-service-qti.xml \
  "$OUT/etc/vintf/manifest/" 2>/dev/null || true

echo "==> 结果"
find "$OUT" -type f -printf '%p %s bytes\n'
cat <<'EOF'
下一步：
  1) 用 ldcheck 查缺失依赖：
     ldcheck -p system/lib64:vendor/lib64 -d vendor/bin/qseecomd
  2) 缺的 .so 从 /vendor/lib64 或 /system/lib64 补进 recovery/root 对应路径
  3) 在 init.recovery.qcom.rc 里 import /init.recovery.qcom_decrypt.rc
EOF
