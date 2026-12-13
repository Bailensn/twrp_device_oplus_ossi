# 高通 FBE 解密公共文件（若使用 android_device_qcom_twrp-common）
PRODUCT_PACKAGES += \
    qcom_decrypt \
    qcom_decrypt_fbe

# fastbootd 与逻辑分区工具由 twrp-16.0 manifest 提供
PRODUCT_PACKAGES += \
    fastbootd \
    lptools

# recovery/root/ 下的文件由构建系统自动打包进 ramdisk，无需 PRODUCT_COPY_FILES

# 属性：first_api_level 必须显式给当前 ROM 的 36，不能用 YARP 默认的 10000
# （10000 会让 vold 选错 dm-default-key 格式，导致 "Invalid keysize"）
PRODUCT_SYSTEM_DEFAULT_PROPERTIES += \
    ro.product.first_api_level=36 \
    ro.build.version.sdk=37 \
    ro.boot.dynamic_partitions=true \
    vendor.gatekeeper.disable_spu=true
