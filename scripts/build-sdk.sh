#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SDK_BASE_URL="${SDK_BASE_URL:-https://downloads.openwrt.org/snapshots/targets/qualcommbe/ipq95xx}"
OUT="$ROOT/out"
WORK="$ROOT/sdk-work"

rm -rf "$WORK" "$OUT"
mkdir -p "$WORK" "$OUT"

echo "::group::Download official qualcommbe/ipq95xx SDK"
sdk_tar="$(curl -fsSL "$SDK_BASE_URL/" | grep -oE 'openwrt-sdk-qualcommbe-ipq95xx_[^"]+\.tar\.zst' | head -n1)"
if [ -z "$sdk_tar" ]; then
  echo "Failed to find SDK tarball at $SDK_BASE_URL"
  exit 1
fi
echo "Downloading $sdk_tar"
curl -fL -o "$WORK/$sdk_tar" "$SDK_BASE_URL/$sdk_tar"
tar --zstd -xf "$WORK/$sdk_tar" -C "$WORK"
rm -f "$WORK/$sdk_tar"
SDK_DIR="$(find "$WORK" -maxdepth 1 -type d -name 'openwrt-sdk-*' | head -n1)"
mkdir -p "$ROOT/cache/dl" "$ROOT/cache/ccache"
cp -rn "$SDK_DIR/dl/." "$ROOT/cache/dl/" 2>/dev/null || true
rm -rf "$SDK_DIR/dl" "$SDK_DIR/.ccache"
ln -sfn "$ROOT/cache/dl" "$SDK_DIR/dl"
ln -sfn "$ROOT/cache/ccache" "$SDK_DIR/.ccache"
echo "max_size = 1.5G" > "$ROOT/cache/ccache/ccache.conf"
echo "::endgroup::"

cd "$SDK_DIR"

echo "::group::Update base feed & apply patches/BDFs"
./scripts/feeds update base
./scripts/feeds install mac80211 ipq-wifi

mkdir -p feeds/base/kernel/mac80211/patches/ath11k
cp -v "$ROOT"/patches/ath11k/*.patch feeds/base/kernel/mac80211/patches/ath11k/

mkdir -p feeds/base/firmware/ipq-wifi/src
cp -v "$ROOT"/bdf/* feeds/base/firmware/ipq-wifi/src/

# Bump PKG_RELEASE so apk treats patched packages as newer than official snapshot packages
sed -i -E 's/^(PKG_RELEASE:=)([0-9]+)$/\1\200/' feeds/base/kernel/mac80211/Makefile
sed -i -E 's/^(PKG_RELEASE:=)([0-9]+)$/\1\200/' feeds/base/firmware/ipq-wifi/Makefile
echo "::endgroup::"

echo "::group::Configure & compile mac80211 + ipq-wifi"
make defconfig >/dev/null
cat >> .config <<'EOF'
CONFIG_CCACHE=y
CONFIG_PACKAGE_kmod-ath11k=m
CONFIG_PACKAGE_kmod-ath11k-ahb=m
CONFIG_PACKAGE_kmod-ath11k-pci=m
CONFIG_PACKAGE_ipq-wifi-jiorouter_ax6000-jidu6111=m
CONFIG_PACKAGE_ipq-wifi-jiorouter_ax6000-jidu6411=m
CONFIG_PACKAGE_ipq-wifi-jiorouter_ax6000-jidu6611=m
CONFIG_PACKAGE_ipq-wifi-jiorouter_ax6000-jidu6711=m
CONFIG_PACKAGE_ipq-wifi-jiorouter_ax6000-jidu6811=m
CONFIG_PACKAGE_ipq-wifi-jiorouter_ax6000-jidu6911=m
EOF
make defconfig >/dev/null

make package/mac80211/compile -j"$(nproc)"
make package/ipq-wifi/compile -j"$(nproc)"
make package/index
echo "::endgroup::"

echo "::group::Collect & index overlay packages"
PKG_SRC="$SDK_DIR/bin/targets/qualcommbe/ipq95xx/packages"
cp -v "$PKG_SRC"/kmod-ath11k*.apk "$OUT/"
cp -v "$PKG_SRC"/kmod-cfg80211*.apk "$OUT/"
cp -v "$PKG_SRC"/kmod-mac80211*.apk "$OUT/"
cp -v "$PKG_SRC"/kmod-qcom-qmi-helpers*.apk "$OUT/"
cp -v "$PKG_SRC"/ipq-wifi-jiorouter_ax6000-jidu6*.apk "$OUT/"

if [ -f "$SDK_DIR/private-key.pem" ]; then
  (cd "$OUT" && "$SDK_DIR/staging_dir/host/bin/apk" mkndx \
    --root "$SDK_DIR" --keys-dir "$SDK_DIR" --allow-untrusted \
    --sign "$SDK_DIR/private-key.pem" --output packages.adb *.apk)
  [ -f "$SDK_DIR/public-key.pem" ] && cp "$SDK_DIR/public-key.pem" "$OUT/public-key.pem"
else
  (cd "$OUT" && "$SDK_DIR/staging_dir/host/bin/apk" mkndx \
    --root "$SDK_DIR" --keys-dir "$SDK_DIR" --allow-untrusted \
    --output packages.adb *.apk)
fi

vermagic="$(grep -oE 'LINUX_VERMAGIC:=\$\(if \$\(LINUX_VERMAGIC\),\$\(LINUX_VERMAGIC\),[a-f0-9]+\)' "$SDK_DIR/include/kernel.mk" | grep -oE '[a-f0-9]{32}' || echo unknown)"
echo "VERMAGIC=$vermagic" > "$ROOT/sdk-info.env"
echo "SDK_TAR=$sdk_tar" >> "$ROOT/sdk-info.env"
ls -lh "$OUT"
echo "::endgroup::"
