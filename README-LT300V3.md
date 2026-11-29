# Cudy LT300 v3 (MT7628 + MeiG SLM770A) - OpenWrt 25.12 build

## Quick start

    ./start.sh          # feeds update/install, .config, first-boot defaults
    ./start.sh build    # the same + make download + make

Image: `bin/targets/ramips/mt76x8/*cudy_lt300-v3*`.
For the first-boot defaults to apply, flash **without keeping settings**.

## Layout

| Path | What |
|---|---|
| `start.sh` | prepares the buildroot |
| `lt300v3/config/lt300v3.config` | full working .config (copied to `.config`, then `make defconfig`) |
| `lt300v3/files/` | rootfs overlay, copied to `files/` (OpenWrt ignores `/files` in git) |
| `package/*` | modem packages, vendored and already patched for SLM770A |
| `lt300v3/meig-slm770a/` | the patches themselves (`apply.sh`), to re-apply after updating packages |
| `lt300v3/UPSTREAM.txt` | where each vendored package came from (repo + commit) |

## Target and build options

- ramips / mt76x8 / `DEVICE_cudy_lt300-v3`, musl, GCC 14.3, apk, signed packages
- Kernel compiled with `-O2` (`KERNEL_CC_OPTIMIZE_FOR_PERFORMANCE`) instead of `-Os`
- Userspace `-Os -mips32r2 -mtune=24kc`, MIPS16 (`USE_MIPS16`) - smaller binaries, more free RAM/flash
- Squashfs block 1024 KB (better compression), stripped `/proc`, `sstrip`
- No kallsyms, no debug info, no swap, no ELF core dumps
- `kmod-nft-offload` - software flow offloading available (Firewall -> Routing/NAT Offloading)
- SQM with CAKE (`sqm-scripts`, `kmod-sched-cake`, `luci-app-sqm`)

## Packages (main)

- **LuCI**: luci (luci-light, bootstrap), luci-app-firewall, luci-app-package-manager,
  luci-app-sqm, luci-proto-ipv6, luci-proto-ppp
- **Modem (4IceG / obsy, patched)**: luci-app-3ginfo-lite, luci-app-modemdata + modemdata,
  luci-app-modemband + modemband, luci-app-sms-tool-js, luci-app-atcommands,
  luci-app-lite-watchdog; sms-tool, comgt/chat, uqmi, wwan
- **Modem drivers**: kmod-usb-serial-option, kmod-usb-serial-wwan, kmod-usb-net-rndis,
  kmod-usb-net-cdc-ether, kmod-usb-net-qmi-wwan, kmod-usb-wdm
- **Wi-Fi**: kmod-mt7603, wpad-basic-mbedtls, iw
- **Network**: firewall4/nftables, dnsmasq, odhcpd-ipv6only, odhcp6c, ppp/pppoe,
  curl, ca-bundle
- Not included on purpose: watchcat, luci-app-atinout (duplicate "AT Commands" menu),
  luci-app-modemdefine (conflicts with luci-app-modemdata)

Full list: `grep '^CONFIG_PACKAGE_.*=y' lt300v3/config/lt300v3.config`.

## SLM770A fixes (already in package/)

- `3ginfo.sh`, `modemdata/params.sh`: one chained AT command -> one command at a time
  (the modem answers ERROR to the long chain); `at+cereg` -> `at+cereg?`
- New `2dee4d57` files for 3ginfo-lite, modemdata, modemband (bands via `AT^SYSCFGEX`)

## First-boot defaults (`lt300v3/files`)

- `10-lt300v3`: LAN +192.168.10.1, led_internet mode link; radio0 enabled, `cell_density 1`, SSID `Cudy_LT300v3`, WPA2-PSK `12345678`
- `99-meig-slm770a`: `/dev/ttyUSB2` + `wwan` for 3ginfo-lite, sms-tool-js, atcommands,
  modemband; modem defined in modemdata
- `/usr/bin/signal-led.sh` (cron, every minute): white:signal1..3 from RSRP (0 = no signal)
- `/usr/bin/band.sh`: console band manager (`band.sh /dev/ttyUSB2 show|info|set "3 20"|all`)

## Updating a vendored package

    git clone --depth 1 <url from UPSTREAM.txt> /tmp/up
    rm -rf package/<name> && cp -a /tmp/up package/<name> && rm -rf package/<name>/.git /tmp/up
    sh lt300v3/meig-slm770a/apply.sh
    # update the commit in lt300v3/UPSTREAM.txt, then commit
