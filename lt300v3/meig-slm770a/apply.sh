#!/bin/sh
# MeiG SLM770A (2dee:4d57) support for 4IceG/obsy modem packages.
# Run from OpenWrt buildroot:  sh /path/to/meig-slm770a/apply.sh
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
BR=$(pwd)
[ -f "$BR/rules.mk" ] || { echo "[!] Run from OpenWrt buildroot root"; exit 1; }

LOOP='for c in "AT+CSQ" "AT+COPS=3,0" "AT+COPS?" "AT+COPS=3,2" "AT+COPS?" "AT+CREG=2" "AT+CREG?" "AT+CEREG=2" "AT+CEREG?" "AT+CPIN?"; do sms_tool -D -d $DEVICE at "$c"; done'

find_one() { find "$BR/package" "$BR/feeds" -path "*$1" -not -path '*/.git/*' 2>/dev/null | head -1; }

# --- 3ginfo-lite ---
F=$(find_one 'usr/share/3ginfo-lite/3ginfo.sh')
if [ -n "$F" ]; then
	if grep -q 'for c in "AT+CSQ"' "$F"; then
		echo "[=] 3ginfo.sh already patched"
	else
		sed -i "s|sms_tool -D -d [^ ]* at \"AT+CSQ;+COPS=3,0[^\"]*\"|$LOOP|" "$F"
		grep -q 'for c in "AT+CSQ"' "$F" && echo "[+] 3ginfo.sh: chained AT -> loop" || echo "[!] 3ginfo.sh: chained AT line NOT found"
	fi
	sed -i 's|at "at+cereg"|at "at+cereg?"|' "$F"
	grep -q 'at "at+cereg?"' "$F" && echo "[+] 3ginfo.sh: at+cereg?" || echo "[!] 3ginfo.sh: at+cereg line NOT found"
	install -D -m 644 "$HERE/3ginfo-lite/2dee4d57" "$(dirname "$F")/modem/usb/2dee4d57"
	echo "[+] 3ginfo-lite: modem/usb/2dee4d57"
else
	echo "[-] luci-app-3ginfo-lite not found, skipped"
fi

# --- modemband ---
D=$(find_one 'files/usr/share/modemband/_quectel_common')
if [ -n "$D" ]; then
	install -m 644 "$HERE/modemband/2dee4d57" "$(dirname "$D")/2dee4d57"
	echo "[+] modemband: 2dee4d57"
else
	echo "[-] modemband not found, skipped"
fi

# --- modemdata ---
P=$(find_one 'usr/share/modemdata/params.sh')
if [ -n "$P" ]; then
	if grep -q 'for c in "AT+CSQ"' "$P"; then
		echo "[=] modemdata params.sh already patched"
	else
		sed -i "s|sms_tool -D -d [^ ]* at \"AT+CSQ;+COPS=3,0[^\"]*\"|$LOOP|" "$P"
		grep -q 'for c in "AT+CSQ"' "$P" && echo "[+] modemdata params.sh: chained AT -> loop" || echo "[!] modemdata params.sh: chained AT line NOT found"
	fi
	install -D -m 644 "$HERE/modemdata/2dee4d57" "$(dirname "$P")/addon/usb/2dee4d57"
	echo "[+] modemdata: addon/usb/2dee4d57"
else
	echo "[-] modemdata not found, skipped"
fi

# --- duplicate "AT Commands" menu: keep luci-app-atcommands, drop luci-app-atinout ---
if [ -f "$BR/.config" ] && grep -q '^CONFIG_PACKAGE_luci-app-atinout=y' "$BR/.config"; then
	sed -i '/CONFIG_PACKAGE_luci-app-atinout=/d; /CONFIG_PACKAGE_atinout=/d' "$BR/.config"
	echo '# CONFIG_PACKAGE_luci-app-atinout is not set' >> "$BR/.config"
	echo '# CONFIG_PACKAGE_atinout is not set' >> "$BR/.config"
	echo "[+] .config: luci-app-atinout disabled (run make defconfig)"
fi

exit 0
