#!/bin/sh
# Cudy LT300 v3 (MeiG SLM770A) - prepare OpenWrt buildroot
#
#   ./start.sh          update/install feeds, write .config, copy defaults
#   ./start.sh build    the same + download sources + build
#
set -e
cd "$(dirname "$0")"
TOP=$(pwd)
L=$TOP/lt300v3

[ -f rules.mk ] && [ -d "$L" ] || { echo "[!] run from OpenWrt buildroot root"; exit 1; }

# packages vendored in package/ - feed copies must not shadow them
VENDORED="luci-app-3ginfo-lite luci-app-atcommands luci-app-lite-watchdog
luci-app-modemband luci-app-modemdata luci-app-sms-tool-js modemband modemdata"

# packages that must end up =y
REQUIRED="$VENDORED sms-tool comgt luci luci-app-sqm sqm-scripts kmod-sched-cake
kmod-usb-net-rndis kmod-usb-serial-option kmod-nft-offload wpad-basic-mbedtls"

echo ">> feeds update"
./scripts/feeds update -a

echo ">> feeds install"
./scripts/feeds install -a
for p in $VENDORED; do
	[ -e "package/feeds/packages/$p" ] || [ -e "package/feeds/luci/$p" ] || continue
	./scripts/feeds uninstall "$p" >/dev/null && echo "   feed copy of $p removed, using package/"
done

echo ">> .config"
cp "$L/config/lt300v3.config" .config
make defconfig >/dev/null

MISSING=""
for p in $REQUIRED; do
	grep -q "^CONFIG_PACKAGE_$p=y" .config || MISSING="$MISSING $p"
done
if [ -n "$MISSING" ]; then
	echo "[!] not selected after defconfig:$MISSING"
	echo "    check: make menuconfig"
	exit 1
fi
echo "   all required packages selected"

# packages that must stay out
for p in watchcat luci-app-watchcat luci-app-atinout luci-app-modemdefine; do
	grep -q "^CONFIG_PACKAGE_$p=y" .config && { echo "[!] $p is selected, should not be"; exit 1; }
done

echo ">> files/ (first-boot defaults)"
mkdir -p files
cp -a "$L/files/." files/
chmod +x files/etc/uci-defaults/* files/usr/bin/band.sh

if [ "$1" = "build" ]; then
	echo ">> download"
	make download -j8
	echo ">> build"
	make -j"$(nproc)" || make -j1 V=s
	echo ">> images:"
	ls -1 bin/targets/ramips/mt76x8/*lt300-v3* 2>/dev/null
else
	echo ""
	echo "Ready. Build with:  make download -j8 && make -j\$(nproc)"
	echo "              or:  ./start.sh build"
fi
