#!/bin/sh
# 生成光猫 shunt 所需的中国大陆 IPv4 表与私有地址段表
# 优先从本机 /usr/share/v2ray/geoip.dat 离线解包（geo2txt），零外网依赖
set -eu

SHUNT_DIR="/etc/shunt"
GEOIP_DAT="/usr/share/v2ray/geoip.dat"
mkdir -p "$SHUNT_DIR"

# 1. 私有/保留/WireGuard 段（防止内网流量落入国外 IP 兜底策略）
cat > "$SHUNT_DIR/private4.txt" <<'EOF'
0.0.0.0/8
10.0.0.0/8
100.64.0.0/10
127.0.0.0/8
169.254.0.0/16
172.16.0.0/12
192.0.0.0/24
192.0.2.0/24
192.168.0.0/16
198.18.0.0/15
224.0.0.0/4
240.0.0.0/4
EOF

# 2. 解包大陆 IPv4 CIDR（支持在线更新 geoip.dat 后的本地即时同步）
TMP_DIR="/tmp/shunt-geo"
rm -rf "$TMP_DIR" && mkdir -p "$TMP_DIR"

if command -v geo2txt >/dev/null 2>&1 && [ -s "$GEOIP_DAT" ]; then
	geo2txt geoip -f "$GEOIP_DAT" -e cn 2>/dev/null \
		| grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/[0-9]+$' | sort -u > "$TMP_DIR/cn4.new" || true
fi

if [ ! -s "$TMP_DIR/cn4.new" ]; then
	echo "shunt-sync-cn: geo2txt unavailable or empty, fetching chnroutes2 fallback..."
	curl -fsSL --connect-timeout 8 --max-time 30 \
		"https://raw.githubusercontent.com/misakaio/chnroutes2/master/chnroutes.txt" \
		| grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/[0-9]+$' | sort -u > "$TMP_DIR/cn4.new"
fi

COUNT=$(wc -l < "$TMP_DIR/cn4.new" 2>/dev/null || echo 0)
if [ "$COUNT" -lt 2000 ]; then
	echo "shunt-sync-cn: invalid cn4 line count ($COUNT), aborting" >&2
	rm -rf "$TMP_DIR"
	exit 1
fi

OLD_HASH=$(sha256sum "$SHUNT_DIR/cn4.txt" 2>/dev/null | awk '{print $1}' || true)
NEW_HASH=$(sha256sum "$TMP_DIR/cn4.new" | awk '{print $1}')

if [ "$OLD_HASH" != "$NEW_HASH" ]; then
	mv "$TMP_DIR/cn4.new" "$SHUNT_DIR/cn4.txt"
	echo "shunt-sync-cn: updated $SHUNT_DIR/cn4.txt ($COUNT CIDRs)"
	if /etc/init.d/shunt enabled 2>/dev/null; then
		/etc/init.d/shunt restart >/dev/null 2>&1 || true
	fi
else
	echo "shunt-sync-cn: $SHUNT_DIR/cn4.txt unchanged ($COUNT CIDRs)"
fi

rm -rf "$TMP_DIR"
