#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/config/build.conf"

: "${DISTRO:=$HOME/distro}"
SOURCES="$DISTRO/sources"
BUILD="$DISTRO/build"
TOOLS="$DISTRO/tools"
SYSROOT="$DISTRO/sysroot"

TARGET="${TARGET:-x86_64-unknown-linux-gnu}"
JOBS="${JOBS:-$(nproc)}"
LINUX_VERSION="7.3.4"

export PATH="$TOOLS/bin:$PATH"
export LC_ALL=C

get_source() {
    local archive="$SOURCES/$1"
    if [[ ! -f "$archive" ]]; then
        echo "Missing archive: $archive" >&2
        exit 1
    fi
    local dir
    dir="$(basename "$archive" | sed 's/\.tar\..*$//')"
    if [[ ! -d "$SOURCES/$dir" ]]; then
        tar -xf "$archive" -C "$SOURCES"
    fi
    echo "$SOURCES/$dir"
}

LINUX="$(get_source "linux-$LINUX_VERSION.tar.xz")"
cd "$LINUX"

make mrproper
make ARCH=x86_64 defconfig

# Ensure common real-hardware, VM, and USB-Ethernet drivers + AF_PACKET are built-in
./scripts/config \
    --enable CONFIG_DEVTMPFS \
    --enable CONFIG_DEVTMPFS_MOUNT \
    --enable CONFIG_CGROUPS \
    --enable CONFIG_INOTIFY_USER \
    --enable CONFIG_SIGNALFD \
    --enable CONFIG_TIMERFD \
    --enable CONFIG_EPOLL \
    --enable CONFIG_FHANDLE \
    --enable CONFIG_AUTOFS_FS \
    --enable CONFIG_TMPFS_POSIX_ACL \
    --enable CONFIG_TMPFS_XATTR \
    --enable CONFIG_DMIID \
    --enable CONFIG_PSI \
    --enable CONFIG_NAMESPACES \
    --enable CONFIG_NET_NS \
    --enable CONFIG_PACKET \
    --enable CONFIG_NETDEVICES \
    --enable CONFIG_ETHERNET \
    --enable CONFIG_VIRTIO_PCI \
    --enable CONFIG_VIRTIO_NET \
    --enable CONFIG_E100 \
    --enable CONFIG_E1000 \
    --enable CONFIG_E1000E \
    --enable CONFIG_IGB \
    --enable CONFIG_IGC \
    --enable CONFIG_IXGBE \
    --enable CONFIG_R8169 \
    --enable CONFIG_TIGON3 \
    --enable CONFIG_BNX2 \
    --enable CONFIG_ATL1C \
    --enable CONFIG_ALX \
    --enable CONFIG_PCNET32 \
    --enable CONFIG_VMXNET3 \
    --enable CONFIG_USB_NET_DRIVERS \
    --enable CONFIG_USB_NET_CDCETHER \
    --enable CONFIG_USB_NET_CDC_NCM \
    --enable CONFIG_USB_NET_RNDIS_HOST \
    --enable CONFIG_USB_RTL8152 \
    --enable CONFIG_USB_NET_AX88179_178A

make ARCH=x86_64 olddefconfig
make -j"$JOBS" ARCH=x86_64 CROSS_COMPILE="$TARGET-" bzImage modules

mkdir -p "$SYSROOT/boot"
cp arch/x86/boot/bzImage "$SYSROOT/boot/vmlinuz-$LINUX_VERSION"
cp System.map "$SYSROOT/boot/System.map-$LINUX_VERSION"
cp .config "$SYSROOT/boot/config-$LINUX_VERSION"

make ARCH=x86_64 CROSS_COMPILE="$TARGET-" INSTALL_MOD_PATH="$SYSROOT" modules_install
