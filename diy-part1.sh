#!/bin/bash
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part1.sh
# Description: OpenWrt DIY script part 1 (Before Update feeds)
#
# Copyright (c) 2019-2024 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

# Uncomment a feed source
#sed -i 's/^#\(.*helloworld\)/\1/' feeds.conf.default

# Add MosDNS v5 (patched mosdns + luci-app-mosdns + geo2txt)
rm -rf package/luci-app-mosdns
git clone --depth=1 -b v5 https://github.com/sbwml/luci-app-mosdns.git package/luci-app-mosdns

# Add nftables-based Internet Time Control (zero kernel module, Linux 6.18 native)
rm -rf package/luci-app-timecontrol
git clone --depth=1 https://github.com/sirpdboy/luci-app-timecontrol.git package/luci-app-timecontrol
