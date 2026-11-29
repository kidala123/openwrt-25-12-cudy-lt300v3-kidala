# MeiG SLM770A (2dee:4d57) - Cudy LT300 v3

Run from the OpenWrt buildroot root, after cloning the packages:

    tar xzf meig-slm770a.tar.gz
    sh meig-slm770a/apply.sh

| File | Where it goes | What it does |
|---|---|---|
| 3ginfo-lite/2dee4d57 | 3ginfo-lite/modem/usb/ | RSSI/RSRP/RSRQ, TAC, mode, IMEI/IMSI/ICCID, model, FW, protocol (+ band/PCI/EARFCN/SINR/temp if the modem answers AT+SGCELLINFOEX? / AT+TEMP) |
| modemband/2dee4d57 | modemband/ | bands via AT^SYSCFGEX (1 3 5 7 8 20 28), CFUN restart + ifup wwan |
| modemdata/2dee4d57 | modemdata/addon/usb/ | the same for luci-app-modemdata |
| files/usr/bin/band.sh | /usr/bin/band.sh | your band menu, generic mask, `band.sh /dev/ttyUSB2 show|info|set "3 20"|all` |
| files/etc/uci-defaults/99-meig-slm770a | first boot | ports /dev/ttyUSB2 + iface wwan for 3ginfo, sms-tool-js, atcommands, modemband, modemdata (modem defined) |

apply.sh also patches 3ginfo.sh and modemdata params.sh: one chained AT command -> one command at a time (the modem answers ERROR to the long chain), at+cereg -> at+cereg?.
apply.sh also disables luci-app-atinout in .config (duplicate "AT Commands" menu with luci-app-atcommands).
