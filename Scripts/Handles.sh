#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

FEEDS_PATH="./feeds"
PACKAGE_PATH="./package"

#修改argon主题字体和颜色
if [ -d "$PACKAGE_PATH/luci-theme-argon" ]; then
	echo " "
	if sed -i "s/primary '.*'/primary '#31a1a1'/g; s/'0.2'/'0.5'/g; s/'none'/'bing'/g; s/'600'/'normal'/g" \
		"$PACKAGE_PATH/luci-theme-argon/luci-app-argon-config/root/etc/config/argon"; then
		echo "theme-argon has been fixed!"
	else
		echo "theme-argon fix failed; continuing!"
	fi
fi

#修改aurora菜单式样
if [ -d "$PACKAGE_PATH/luci-app-aurora-config" ]; then
	echo " "
	if find "$PACKAGE_PATH/luci-app-aurora-config/root/usr/share/aurora/" -type f -name '*.template' -exec \
		sed -i "s/nav_type '.*'/nav_type 'dropdown'/g; s/struct_radius_base '.*'/struct_radius_base '0.125rem'/g" {} +; then
		echo "theme-aurora has been fixed!"
	else
		echo "theme-aurora fix failed; continuing!"
	fi
fi

#修改mini-diskmanager菜单位置
if [ -d "$PACKAGE_PATH/luci-app-mini-diskmanager" ]; then
	echo " "
	if sed -i "s/services/system/g" \
		"$PACKAGE_PATH/luci-app-mini-diskmanager/luci-app-mini-diskmanager/root/usr/share/luci/menu.d/luci-app-mini-diskmanager.json"; then
		echo "mini-diskmanager has been fixed!"
	else
		echo "mini-diskmanager fix failed; continuing!"
	fi
fi

#修改natmapt菜单位置
if [ -d "$PACKAGE_PATH/luci-app-natmapt" ]; then
	echo " "
	if sed -i "s/network/services/g" \
		"$PACKAGE_PATH/luci-app-natmapt/root/usr/share/luci/menu.d/luci-app-natmap.json"; then
		echo "natmapt has been fixed!"
	else
		echo "natmapt fix failed; continuing!"
	fi
fi

#修复Rust编译失败
if [ -d "$FEEDS_PATH/packages/lang/rust" ]; then
	echo " "
	if sed -i 's/ci-llvm=true/ci-llvm=false/g' \
		"$FEEDS_PATH/packages/lang/rust/Makefile"; then
		echo "rust has been fixed!"
	else
		echo "rust fix failed; continuing!"
	fi
fi


# 复制自定义文件到固件
if [ -d "$GITHUB_WORKSPACE/files" ]; then
    echo "Copying custom files..."
    mkdir -p ./files
    cp -rf "$GITHUB_WORKSPACE/files/." ./files/
    echo "Custom files copied successfully!"
    
fi

# LibWrt 适配：补齐 Settings.sh 需要的目录；无 Wi-Fi 配置移除设备包中的无线组件
if [[ "${WRT_SOURCE,,}" == *"libwrt"* ]]; then
	mkdir -p ./target/linux/qualcommax/base-files/etc/uci-defaults ./target/linux/qualcommax/dts

	if [[ "${WRT_CONFIG,,}" == *"wifi-no"* ]]; then
		MK="./target/linux/qualcommax/image/ipq807x.mk"
		if [ -f "$MK" ]; then
			python3 - "$MK" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
old = "DEVICE_PACKAGES := ipq-wifi-xiaomi_ax3600 kmod-ath10k-ct-smallbuffers ath10k-firmware-qca9887-ct \\\n\t\t-kmod-usb3"
new = "DEVICE_PACKAGES := \\\n\t\t-kmod-usb3"
if old in s:
    s = s.replace(old, new)
    print("libwrt ax3600 wifi device packages removed")
else:
    print("libwrt ax3600 device packages pattern not found")
open(p, "w", encoding="utf-8").write(s)
PY
		fi
	fi
fi
