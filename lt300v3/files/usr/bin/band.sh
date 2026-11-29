#!/bin/sh

# LTE Band Manager - MeiG SLM770A (Cudy LT300 v3)
# Usage: band.sh [device]   (default: /dev/ttyUSB2)
#        band.sh [device] show | info | set "3 7 20" | all
# Requires: sms_tool

DEV="${1:-/dev/ttyUSB2}"
SUPPORTED="1 3 5 7 8 20 28"
IFACE="wwan"

at() { sms_tool -d "$DEV" at "$1" | tr -d '\r'; }

bandname() {
	case $1 in
		1)  echo "B1  - 2100 MHz";;
		3)  echo "B3  - 1800 MHz";;
		5)  echo "B5  -  850 MHz";;
		7)  echo "B7  - 2600 MHz";;
		8)  echo "B8  -  900 MHz";;
		20) echo "B20 -  800 MHz";;
		28) echo "B28 -  700 MHz";;
		*)  echo "B$1";;
	esac
}

# band list -> hex mask (band N = bit N-1)
mask() {
	local sum=0 b ok s
	for b in $1; do
		ok=0
		for s in $SUPPORTED; do [ "$b" = "$s" ] && ok=1; done
		if [ $ok -eq 1 ]; then
			sum=$(( sum | (1 << (b - 1)) ))
		else
			echo "[!] Unsupported band: $b (skipped)" >&2
		fi
	done
	printf "%X" "$sum"
}

decode_bands() {
	local dec b
	dec=$(printf "%d" "0x$1" 2>/dev/null) || { echo "  [!] Cannot parse: $1"; return; }
	echo "  Enabled LTE bands:"
	for b in $SUPPORTED; do
		[ $(( (dec >> (b - 1)) & 1 )) -eq 1 ] && echo "    $(bandname $b)"
	done
}

show_current() {
	local raw lteband
	echo "--- Configured bands (AT^SYSCFGEX?) ---"
	raw=$(at "AT^SYSCFGEX?")
	echo "$raw"
	lteband=$(echo "$raw" | awk -F[:,] '/^\^SYSCFGEX:/ {gsub(/[ "]/,"",$6); print $6}')
	[ -n "$lteband" ] && decode_bands "$lteband"
	echo ""
	echo "--- Active connection (AT^SYSINFOEX) ---"
	at "AT^SYSINFOEX"
}

network_info() {
	local cops csq cesq cereg mcc act rssi rsrp rsrq stat
	cops=$(at "AT+COPS=3,2;+COPS?" | grep '^+COPS:')
	csq=$(at "AT+CSQ" | awk -F[:,] '/^\+CSQ/ {gsub(/ /,"",$2); print $2}')
	cesq=$(at "AT+CESQ" | grep '^+CESQ:')
	cereg=$(at "AT+CEREG?" | grep '^+CEREG:')

	mcc=$(echo "$cops" | cut -d'"' -f2)
	act=$(echo "$cops" | awk -F, '{print $4}')
	case $act in 0) act="GSM (2G)";; 2) act="UMTS (3G)";; 7) act="LTE (4G)";; *) act="Unknown ($act)";; esac

	[ -n "$csq" ] && [ "$csq" -le 31 ] 2>/dev/null && rssi="$(( csq * 2 - 113 )) dBm" || rssi="n/a"
	rsrp=$(echo "$cesq" | awk -F[:,] '{gsub(/ /,"",$7); if ($7!=255) print $7-141 " dBm"; else print "n/a"}')
	rsrq=$(echo "$cesq" | awk -F[:,] '{gsub(/ /,"",$6); if ($6!=255) printf "%.1f dB", -20+$6*0.5; else print "n/a"}')

	stat=$(echo "$cereg" | awk -F, '{print $2}')
	case $stat in 1) stat="Registered (home)";; 5) stat="Registered (roaming)";; 2) stat="Searching";; 3) stat="Denied";; *) stat="Not registered ($stat)";; esac

	echo "  Operator : ${mcc:-unknown}"
	echo "  Network  : $act"
	echo "  RSSI     : $rssi (CSQ=$csq)"
	echo "  RSRP     : $rsrp"
	echo "  RSRQ     : $rsrq"
	echo "  Status   : $stat"
}

restart_modem() {
	echo ">> Restarting radio (CFUN=0 -> CFUN=1)..."
	at "AT+CFUN=0" >/dev/null; sleep 3
	at "AT+CFUN=1" >/dev/null; sleep 5
	echo ">> Restarting interface $IFACE..."
	ifup "$IFACE" 2>/dev/null; sleep 3
}

apply() {
	local h resp
	h=$(mask "$1")
	if [ -z "$h" ] || [ "$h" = "0" ]; then
		echo "[!] No valid bands given"; return 1
	fi
	echo ">> Bands: $1"
	echo ">> Hex mask: $h"
	# "03"=LTE only, 40000000=2G/3G no change, 3=roaming no change, 2=CS+PS,
	# $h=LTE mask, 0=bands 65+ off, 1=save
	resp=$(at "AT^SYSCFGEX=\"03\",40000000,3,2,$h,0,,,1")
	echo "$resp"
	echo "$resp" | grep -q "ERROR" && { echo "[!] Failed to apply bands"; return 1; }
	restart_modem
	echo ">> Verifying..."
	show_current
}

apply_all() {
	local resp
	echo ">> Restoring all bands (auto mode)..."
	resp=$(at "AT^SYSCFGEX=\"00\",all,0,2,all,all,,,1")
	echo "$resp"
	echo "$resp" | grep -q "ERROR" && { echo "[!] Failed"; return 1; }
	restart_modem
	show_current
}

debug_at() {
	printf "Enter AT command: "
	read -r cmd
	echo "--- response ---"; at "$cmd"; echo "----------------"
}

# --- non-interactive mode ---
case "$2" in
	show) show_current; exit 0;;
	info) network_info; exit 0;;
	set)  apply "$3"; exit $?;;
	all)  apply_all; exit $?;;
esac

# --- menu ---
while true; do
	echo "
=== MeiG SLM770A Band Manager === (dev: $DEV)

  1) Show current bands
  2) Network info
  3) Germany (all DE)  B1+B3+B7+B8+B20+B28
  4) Low bands         B8+B20+B28  - best coverage
  5) High bands        B1+B3+B7    - best speed
  6) Custom bands      (supported: $SUPPORTED)
  7) All bands         auto mode (reset)
  d) Debug raw AT command
  q) Quit
"
	printf "> "
	read -r o || exit 0
	echo ""
	case $o in
		1) show_current ;;
		2) network_info ;;
		3) apply "1 3 7 8 20 28" ;;
		4) apply "8 20 28" ;;
		5) apply "1 3 7" ;;
		6) printf "Enter bands (e.g. 3 7 20): "; read -r b; apply "$b" ;;
		7) apply_all ;;
		d) debug_at ;;
		q) exit 0 ;;
		*) echo "[!] Invalid choice" ;;
	esac
	echo "--------------------------------"
done
