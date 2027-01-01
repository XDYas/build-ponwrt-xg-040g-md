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
FW4_RULESET=$(find package -path '*/firewall4/files/usr/share/firewall4/templates/ruleset.uc' -print -quit)
[ -n "$FW4_RULESET" ] || { echo "ERROR: firewall4 ruleset.uc not found"; exit 1; }
if grep -qF 'meta l4proto { tcp, udp } flow offload @ft;' "$FW4_RULESET"; then
  sed -i 's|meta l4proto { tcp, udp } flow offload @ft;|meta mark \& 0xff000000 == 0 meta l4proto { tcp, udp } flow offload @ft;|g' "$FW4_RULESET"
  grep -qF 'meta mark & 0xff000000 == 0 meta l4proto { tcp, udp } flow offload @ft;' "$FW4_RULESET" || exit 1
  echo "Patched $FW4_RULESET to skip flowtable offload for shunt-marked flows"
fi
