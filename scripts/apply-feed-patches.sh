#!/bin/sh
set -eu

die() {
	printf '%s\n' "apply-feed-patches: $*" >&2
	exit 1
}

[ "$#" -le 1 ] || die "usage: $0 [luci-feed-directory]"
repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
patch_dir="$repo_root/patches/feeds/luci"
feed_dir=${1:-"$repo_root/feeds/luci"}
[ -d "$feed_dir" ] || die "LuCI feed is missing; run ./scripts/feeds update -a first"
feed_dir=$(CDPATH= cd -- "$feed_dir" && pwd -P)
feed_root=$(git -C "$feed_dir" rev-parse --show-toplevel 2>/dev/null) || die "LuCI feed is not a Git checkout"
[ "$feed_root" = "$feed_dir" ] || die "expected a separate Git checkout at $feed_dir"
feed_head=$(git -C "$feed_dir" rev-parse HEAD)

set -- "$patch_dir"/*.patch
[ -f "$1" ] || die "no LuCI patches found in $patch_dir"
if git -C "$feed_dir" apply --check --whitespace=error-all "$@" 2>/dev/null; then
	git -C "$feed_dir" apply --whitespace=error-all "$@"
	printf '%s\n' "LuCI patches applied at $feed_head"
elif git -C "$feed_dir" apply --reverse --check --whitespace=error-all "$@" 2>/dev/null; then
	printf '%s\n' "LuCI patches are already applied at $feed_head"
else
	git -C "$feed_dir" apply --check --whitespace=error-all "$@" >&2 || :
	die "patches conflict or are only partly applied; inspect the feed changes (nothing was reset or discarded)"
fi

# Register /etc/config/device_aliases in luci-mod-status conffiles (resilient to PKG_RELEASE bumps)
status_mk="$feed_dir/modules/luci-mod-status/Makefile"
[ -f "$status_mk" ] || die "missing $status_mk"
if ! grep -qF '/etc/config/device_aliases' "$status_mk"; then
	python3 - "$status_mk" <<'PY'
import sys
path = sys.argv[1]
with open(path, 'r', encoding='utf-8') as f:
    data = f.read()
marker = 'include ../../luci.mk\n'
if marker not in data:
    raise SystemExit(f'cannot find "{marker.strip()}" in {path}')
block = 'define Package/luci-mod-status/conffiles\n/etc/config/device_aliases\nendef\n\n'
with open(path, 'w', encoding='utf-8') as f:
    f.write(data.replace(marker, block + marker, 1))
PY
	printf '%s\n' "Registered /etc/config/device_aliases in luci-mod-status/Makefile"
fi

# Append zh_Hans translations idempotently (resilient to upstream base.po drift)
po_extra="$patch_dir/device-aliases.zh_Hans.po"
base_po="$feed_dir/modules/luci-base/po/zh_Hans/base.po"
if [ -f "$po_extra" ] && [ -f "$base_po" ]; then
	if ! grep -qF 'msgid "Edit hostname"' "$base_po"; then
		printf '\n' >> "$base_po"
		cat "$po_extra" >> "$base_po"
		printf '%s\n' "Appended zh_Hans translations to luci-base/po/zh_Hans/base.po"
	fi
fi
