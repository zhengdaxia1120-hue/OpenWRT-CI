#!/bin/bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

FEEDS_PATH="./feeds"
PACKAGE_PATH="./package"

#修改argon主题字体和颜色
ARGON_CFG="$PACKAGE_PATH/luci-theme-argon/luci-app-argon-config/root/etc/config/argon"
if [ -f "$ARGON_CFG" ]; then
	echo " "
	if sed -i "s/primary '.*'/primary '#31a1a1'/g; s/'0.2'/'0.5'/g; s/'none'/'bing'/g; s/'600'/'normal'/g" "$ARGON_CFG"; then
		echo "theme-argon has been fixed!"
	else
		echo "theme-argon fix failed; continuing!"
	fi
else
	echo "theme-argon config not found, skipped"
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

# 无 WIFI 配置：移除所有设备包中的无线组件
if [[ "${WRT_CONFIG,,}" == *"wifi-no"* ]]; then
	python3 - <<'PY'
import glob, re

WIFI = re.compile(r'wifi|ath10k|ath11k|wpad|hostapd|wireless|nss-wifi', re.I)
DEV = re.compile(r'(define Device/\S+.*?endef)', re.S)
PKG = re.compile(r'(DEVICE_PACKAGES\s*:=)((?:[^\n]*\\\n)*[^\n]*)')

for p in glob.glob('./target/linux/qualcommax/image/*.mk'):
    s = open(p, encoding='utf-8').read()

    def fix_dev(dm):
        blk = dm.group(1)
        dev = blk.split()[1]

        def fix_pkg(pm):
            toks = pm.group(2).replace('\\\n', ' ').split()
            hit = [t for t in toks if WIFI.search(t)]
            kept = [t for t in toks if not WIFI.search(t)]
            if hit:
                print(f"{p} {dev}: removed {hit}")
            return pm.group(1) + ' \\\n\t\t' + ' '.join(kept)

        return PKG.sub(fix_pkg, blk, count=1)

    ns = DEV.sub(fix_dev, s)
    if ns != s:
        open(p, 'w', encoding='utf-8').write(ns)
        print(f"updated: {p}")
PY
fi

# AX3600 交换 WAN/LAN 口
BOARD="./target/linux/qualcommax/ipq807x/base-files/etc/board.d/02_network"
if [ ! -f "$BOARD" ]; then
	echo "board file not found: $BOARD"
else
	python3 - "$BOARD" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
m = re.search(r'xiaomi,ax3600[^\n]*\)\n(.*?);;', s, re.S)
if not m:
    print("ax3600 case not found")
    sys.exit(0)
blk = m.group(0)
nb, n = re.subn(r'ucidef_set_interfaces_lan_wan "([^"]+)" "([^"]+)"',
                lambda x: f'ucidef_set_interfaces_lan_wan "{x.group(2)}" "{x.group(1)}"',
                blk, count=1)
if n:
    open(p, 'w', encoding='utf-8').write(s.replace(blk, nb, 1))
    print("ax3600 wan/lan swapped")
else:
    print("ucidef_set_interfaces_lan_wan not found in ax3600 block")
PY
fi
