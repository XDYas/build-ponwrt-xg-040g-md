#!/bin/bash
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#
# Copyright (c) 2019-2024 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

set -euo pipefail

# LuCI status page: CPU per-core usage + Airoha PPE hardware flow table stats
LUCI_RPC=feeds/luci/modules/luci-base/root/usr/share/rpcd/ucode/luci
sed -i "s|popen('top -n1[^;]*;|popen('/sbin/cpuusage');|" "$LUCI_RPC"
grep -q "popen('/sbin/cpuusage')" "$LUCI_RPC" || exit 1

python3 - <<'PY' || exit 1
path = 'feeds/luci/modules/luci-mod-status/htdocs/luci-static/resources/view/status/include/10_system.js'
old = "_('CPU usage (%)'),    cpuusage.cpuusage\n"
new = ("_('CPU usage (%)'),    ...((s) => { s = (s || '?').split('\\n'); "
       "return s[1] ? [ s[0], 'PPE', s[1] ] : [ s[0] ]; })(cpuusage.cpuusage)\n")
with open(path) as f:
    data = f.read()
if old not in data:
    raise SystemExit(1)
with open(path, 'w') as f:
    f.write(data.replace(old, new))
PY

# fw4 flowtable: exclude shunt policy-marked flows (high byte != 0) from offload
# Keeps 100% Airoha AN7581 HW offload for domestic/direct flows while preventing proxy conntrack stalls
FW4_MK=package/network/config/firewall4/Makefile
[ -f "$FW4_MK" ] || { echo "ERROR: $FW4_MK not found"; exit 1; }
if ! grep -q '0xff000000' "$FW4_MK"; then
  python3 - "$FW4_MK" <<'PY' || exit 1
import sys
path = sys.argv[1]
with open(path, 'r', encoding='utf-8') as f:
    data = f.read()
old = '\t$(CP) -a $(PKG_BUILD_DIR)/root/* $(1)/\n'
new = (
    '\t$(CP) -a $(PKG_BUILD_DIR)/root/* $(1)/\n'
    '\t$(SED) \'s|meta l4proto { tcp, udp } flow offload @ft;|meta mark \\& 0xff000000 == 0 meta l4proto { tcp, udp } flow offload @ft;|g\' $(1)/usr/share/firewall4/templates/ruleset.uc\n'
    '\tgrep -qF \'meta mark & 0xff000000 == 0 meta l4proto { tcp, udp } flow offload @ft;\' $(1)/usr/share/firewall4/templates/ruleset.uc\n'
)
if old not in data:
    raise SystemExit(f'install marker not found in {path}')
with open(path, 'w', encoding='utf-8') as f:
    f.write(data.replace(old, new, 1))
PY
  echo "Patched $FW4_MK to exclude shunt-marked flows from flowtable offload"
fi
