# OnePlus Ace 2 / OnePlus 11R (CPH2487 / OP5961L1 / udon)
# 板级名取自官方 recovery 的 prop.default: ro.product.*.device=ossi
$(call inherit-product, device/oplus/ossi/device.mk)

PRODUCT_NAME := twrp_ossi
PRODUCT_DEVICE := ossi
PRODUCT_BRAND := oplus
PRODUCT_MANUFACTURER := oplus
PRODUCT_MODEL := OnePlus Ace 2 / 11R

# system.prop 里 ro.product.device 已按当前 Android 17 ROM 填 OP5913L1，
# 若 OTA/ZIP 断言要求 PHK110 / udon / CPH2487，改 system.prop 那一行后重编即可。
# PRODUCT_DEVICE 保持 ossi 以稳定 out/target/product/ossi 路径与 lunch 名。
