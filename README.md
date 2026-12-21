# JioRouter AX6000 (`JIDU6J11`) — Official Snapshot Overlay Packages

Lightweight OpenWrt SDK build providing patched `ath11k` (`957`–`961`) and 30 dBm `ipq-wifi` `.apk` packages compiled directly against the official `downloads.openwrt.org/snapshots/targets/qualcommbe/ipq95xx/` SDK.

## What's included
* **`ath11k` patches (`patches/ath11k/`):**
  * `957` — Isolate RXDMA page-frag caches (saves RAM on 512 MB devices)
  * `958` — Allocate RXDMA monitor buffers lazily
  * `959` — Scale DP rings on low-memory systems
  * `960` — Disable DFS flags on 5 GHz (`5250–5730 MHz`)
  * `961` — Enable 2.4 GHz Channels 12 & 13
* **30 dBm BDFs (`bdf/`):**
  * `ipq-wifi-jiorouter_ax6000-jidu6111` / `6411` / `6611` / `6711` / `6811` / `6911`

> **Note:** Kernel `Image` / in-tree driver patches (`ARM64_ERRATUM_858921`, `qcom_ppe` EDMA fixes) cannot be shipped via SDK packages — use [`jidu6j11-openwrt`](https://github.com/SahilB69/jidu6j11-openwrt) if you want full images with those included.

## Installing on an official OpenWrt snapshot
Run this directly on the router (it auto-detects your SKU from `/tmp/sysinfo/board_name`):

```sh
apk add --allow-untrusted \
  --repository https://sahilb69.github.io/jidu6j11-official-sdk/repo/packages.adb \
  --upgrade \
  kmod-ath11k kmod-ath11k-ahb kmod-ath11k-pci \
  kmod-mac80211 kmod-cfg80211 kmod-qcom-qmi-helpers \
  "ipq-wifi-$(cat /tmp/sysinfo/board_name | tr , _)"
reboot
```

> Your router must be running the **matching official snapshot** (same kernel `vermagic` as the latest SDK build). If `apk` reports a kernel `vermagic` mismatch, `sysupgrade` to the latest official snapshot first.
