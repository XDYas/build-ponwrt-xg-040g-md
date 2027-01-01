#!/bin/sh
# 旁路由健康探活守护：检测 10.0.10.2 透明代理是否存活
# 连续 3 次不可达时自动撤销 shunt 策略路由（全屋秒切直连防断网），恢复后自动重新启用
set -u

TARGET_HOST="${1:-10.0.10.2}"
TARGET_PORT="${2:-7890}"
STATE_FILE="/tmp/proxy-watchdog.state"
FAIL_FILE="/tmp/proxy-watchdog.fails"
MAX_FAILS=3

probe() {
	# 先用 TCP 连接探活旁路由代理端口（最快最准，说明核心进程真正存活）
	if command -v nc >/dev/null 2>&1; then
		nc -z -w 2 "$TARGET_HOST" "$TARGET_PORT" >/dev/null 2>&1 && return 0
	fi
	curl -fsS --connect-timeout 2 --max-time 3 "http://${TARGET_HOST}:9090/version" >/dev/null 2>&1 && return 0
	return 1
}

CUR_STATE=$(cat "$STATE_FILE" 2>/dev/null || echo "up")
FAILS=$(cat "$FAIL_FILE" 2>/dev/null || echo 0)

if probe; then
	echo 0 > "$FAIL_FILE"
	if [ "$CUR_STATE" = "down" ]; then
		echo "up" > "$STATE_FILE"
		logger -t proxy-watchdog "Side router ${TARGET_HOST}:${TARGET_PORT} recovered, restoring shunt routing"
		/etc/init.d/shunt start >/dev/null 2>&1 || true
	fi
else
	FAILS=$((FAILS + 1))
	echo "$FAILS" > "$FAIL_FILE"
	if [ "$FAILS" -ge "$MAX_FAILS" ] && [ "$CUR_STATE" != "down" ]; then
		echo "down" > "$STATE_FILE"
		logger -t proxy-watchdog "Side router ${TARGET_HOST}:${TARGET_PORT} unreachable (${FAILS}x), failing over shunt to direct WAN"
		/etc/init.d/shunt stop >/dev/null 2>&1 || true
	fi
fi
