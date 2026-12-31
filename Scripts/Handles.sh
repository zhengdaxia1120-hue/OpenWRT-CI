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

# Aliyun AP8220 大分区布局：扩大内核 UBI 卷，与 AX3600 expand layout 一致（同为 IPQ8071 / 128MB NAND）
AP_MK="./target/linux/qualcommax/image/ipq807x.mk"
if [ -f "$AP_MK" ]; then
	python3 - "$AP_MK" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
m = re.search(r'define Device/aliyun_ap8220\n.*?endef', s, re.S)
if not m:
	print("aliyun_ap8220 definition not found, skip large layout")
	sys.exit(0)
blk = m.group(0)
if 'KERNEL_SIZE' in blk:
	print("aliyun_ap8220 KERNEL_SIZE already set, skip")
	sys.exit(0)
new = blk.replace('\tDEVICE_VENDOR := Aliyun',
	'\tDEVICE_VARIANT := (OpenWrt expand layout)\n\tKERNEL_SIZE := 36608k\n\tDEVICE_VENDOR := Aliyun', 1)
s = s.replace(blk, new, 1)
open(p, 'w', encoding='utf-8').write(s)
print("aliyun_ap8220 large layout applied: KERNEL_SIZE 36608k")
PY
else
	echo "ipq807x.mk not found, skip aliyun_ap8220 layout"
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

# AX3600 端口角色与界面标签：机箱 WAN 口(port@2)改为 lan1，port@3/4/5 为 lan2/lan3/wan
# 只对 AX3600 使用单独复制的 dtsi，避免影响 AX6（同样引用 ipq8071-xiaomi.dtsi）
DTS_DIR="./target/linux/qualcommax/dts"
if [ -f "$DTS_DIR/ipq8071-xiaomi.dtsi" ] && [ -f "$DTS_DIR/ipq8071-ax3600.dts" ]; then
	cp -f "$DTS_DIR/ipq8071-xiaomi.dtsi" "$DTS_DIR/ipq8071-xiaomi-ax3600-ports.dtsi"
	python3 - "$DTS_DIR/ipq8071-xiaomi-ax3600-ports.dtsi" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
m = {'swport2': 'lan1', 'swport3': 'lan2', 'swport4': 'lan3', 'swport5': 'wan'}
total = 0
for sp, new in m.items():
    s, n = re.subn(r'(%s: port@\d+ \{\s*reg = <\d+>;\s*label = )"[^"]+"' % sp,
                   lambda x: x.group(1) + '"%s"' % new, s, count=1)
    total += n
    print(f"ax3600 port label {sp} -> {new} (matched {n})")
if total == 0:
    # VIKINGYFY main 的写法：&dpN 节点直接带 label（dp2 对应机箱 WAN 口）
    dm = {'dp2': 'lan1', 'dp3': 'lan2', 'dp4': 'lan3', 'dp5': 'wan'}
    for dp, new in dm.items():
        s, n = re.subn(r'(&%s \{[^}]*?label = )"[^"]+"' % dp,
                       lambda x: x.group(1) + '"%s"' % new, s, count=1)
        print(f"ax3600 port label &{dp} -> {new} (matched {n})")
open(p, 'w', encoding='utf-8').write(s)
PY
	sed -i 's/#include "ipq8071-xiaomi.dtsi"/#include "ipq8071-xiaomi-ax3600-ports.dtsi"/' "$DTS_DIR/ipq8071-ax3600.dts"
else
	echo "ax3600 dts not found, skip port labels"
fi

# AX3600 WAN/LAN 角色：LAN = lan1 lan2 lan3，WAN = wan
BOARD="./target/linux/qualcommax/ipq807x/base-files/etc/board.d/02_network"
if [ -f "$BOARD" ]; then
	python3 - "$BOARD" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
# 角色由 DTS 标签决定（wan 标签已在 dp5/swport5 上），board 无需替换，只做校验
want = 'ucidef_set_interfaces_lan_wan "lan1 lan2 lan3" "wan"'
n = s.count(want)
if n == 1:
    print("ax3600 board roles already lan1 lan2 lan3 / wan (no change needed)")
else:
    print(f"ax3600 board pattern matched {n} times, check manually")
PY
else
	echo "board file not found: $BOARD"
fi

# LibWrt AX3600：DTS 在 files/ 下，端口标签位于 &dpN 节点，与 owrt 一致改为 lan1/lan2/lan3/wan
LIBDTS="./target/linux/qualcommax/files/arch/arm64/boot/dts/qcom"
if [ -f "$LIBDTS/ipq8071-ax3600.dtsi" ] && [ -f "$LIBDTS/ipq8071-ax3600.dts" ]; then
	cp -f "$LIBDTS/ipq8071-ax3600.dtsi" "$LIBDTS/ipq8071-ax3600-ports.dtsi"
	python3 - "$LIBDTS/ipq8071-ax3600-ports.dtsi" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
m = {'dp2': 'lan1', 'dp3': 'lan2', 'dp4': 'lan3', 'dp5': 'wan'}
for node, new in m.items():
    s, n = re.subn(r'(&%s \{[^}]*?label = )"[^"]+"' % node, lambda x: x.group(1) + '"%s"' % new, s, count=1)
    print(f"libwrt ax3600 port label &{node} -> {new} (matched {n})")
open(p, 'w', encoding='utf-8').write(s)
PY
	sed -i 's/#include "ipq8071-ax3600.dtsi"/#include "ipq8071-ax3600-ports.dtsi"/' "$LIBDTS/ipq8071-ax3600.dts"
	[ -f "$LIBDTS/ipq8071-ax3600-stock.dts" ] && sed -i 's/#include "ipq8071-ax3600.dtsi"/#include "ipq8071-ax3600-ports.dtsi"/' "$LIBDTS/ipq8071-ax3600-stock.dts"
else
	echo "libwrt ax3600 dts not found, skip port labels"
fi
