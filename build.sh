#!/usr/bin/env bash
# Build only PipeWire's Bluetooth plugin (libspa-bluez5.so) from this checkout.
# Local patch: reply OK to AT+CCWA so the DJI Mic Mini stays connected.
set -euo pipefail

REPO=$(cd "$(dirname "$0")" && pwd)
BUILD=${BUILD_DIR:-$REPO/build}
ARCH=$(gcc -print-multiarch)
TARGET=spa/plugins/bluez5/libspa-bluez5.so
INSTALLED=/usr/lib/$ARCH/spa-0.2/bluez5/libspa-bluez5.so

DEPS="meson ninja-build pkg-config gcc libbluetooth-dev libdbus-1-dev libglib2.0-dev libsbc-dev
libfreeaptx-dev libldacbt-enc-dev libldacbt-abr-dev liblc3-dev libopus-dev libusb-1.0-0-dev
libmm-glib-dev libudev-dev"

# SKIP_DEP_CHECK=1 if the headers come from somewhere else (PKG_CONFIG_PATH etc.)
if [ -z "${SKIP_DEP_CHECK:-}" ]; then
    missing=()
    for p in $DEPS; do
        dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'ok installed' || missing+=("$p")
    done
    if [ ${#missing[@]} -gt 0 ]; then
        echo "Missing packages. Install them with:"
        echo "    sudo apt install ${missing[*]}"
        exit 1
    fi
fi

rm -rf "$BUILD"
meson setup "$BUILD" "$REPO" --prefix=/usr --buildtype=debugoptimized \
    -Dauto_features=disabled -Dsession-managers=[] \
    -Dspa-plugins=enabled -Dbluez5=enabled -Ddbus=enabled -Dlibusb=enabled \
    -Dbluez5-backend-hfp-native=enabled -Dbluez5-backend-hsp-native=enabled \
    -Dbluez5-backend-native-mm=enabled -Dbluez5-backend-ofono=enabled \
    -Dbluez5-backend-hsphfpd=enabled \
    -Dbluez5-codec-aptx=enabled -Dbluez5-codec-ldac=enabled \
    -Dopus=enabled -Dbluez5-codec-opus=enabled -Dbluez5-codec-lc3=enabled
ninja -C "$BUILD" "$TARGET"

grep -q 'AT+CCWA=' "$BUILD/$TARGET" || { echo "ERROR: the CCWA patch is not in the build"; exit 1; }

cat <<EOF

Built: $BUILD/$TARGET

Install:
    sudo install -m644 $BUILD/$TARGET $INSTALLED
    systemctl --user restart wireplumber

Undo:
    sudo apt install --reinstall libspa-0.2-bluetooth
    systemctl --user restart wireplumber
EOF
