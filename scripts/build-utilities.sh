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

export PATH="$TOOLS/bin:$PATH"
export LC_ALL=C
export CONFIG_SITE=/dev/null

export CC="$TARGET-gcc"
export CXX="$TARGET-g++"
export AR="$TARGET-ar"
export RANLIB="$TARGET-ranlib"
export LD="$TARGET-ld"
export STRIP="$TARGET-strip"

export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
export PKG_CONFIG_PATH=""

mkdir -p "$BUILD/utilities" "$SYSROOT"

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

fix_la_paths() {
    local la
    while IFS= read -r -d '' la; do
        sed -i -E 's#/usr/lib/lib([^[:space:]]+)\.la#-l\1#g' "$la"
    done < <(find "$SYSROOT" -name '*.la' -print0 2>/dev/null)
}

build_autotools() {
    local archive="$1"
    shift

    local src
    src="$(get_source "$archive")"

    local name
    name="$(basename "$src")"

    local build="$BUILD/utilities/$name"

    rm -rf "$build"
    mkdir -p "$build"
    cd "$build"

    "$src/configure" \
        --build="$(gcc -dumpmachine)" \
        --host="$TARGET" \
        --prefix=/usr \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --disable-nls \
        "$@"

    make -j"$JOBS"
    if command -v fakeroot >/dev/null 2>&1; then
        fakeroot make DESTDIR="$SYSROOT" install
    else
        make DESTDIR="$SYSROOT" install
    fi
    fix_la_paths
}

MESON_CROSS="$BUILD/utilities/meson-cross.txt"
cat > "$MESON_CROSS" <<EOF
[binaries]
c = '$CC'
cpp = '$CXX'
ar = '$AR'
strip = '$STRIP'
pkg-config = 'pkg-config'

[built-in options]
c_args = ['--sysroot=$SYSROOT']
cpp_args = ['--sysroot=$SYSROOT']
c_link_args = ['--sysroot=$SYSROOT']
cpp_link_args = ['--sysroot=$SYSROOT']

[host_machine]
system = 'linux'
cpu_family = 'x86_64'
cpu = 'x86_64'
endian = 'little'
EOF

build_meson() {
    local archive="$1"
    shift

    local src
    src="$(get_source "$archive")"

    local name
    name="$(basename "$src")"

    local build="$BUILD/utilities/$name"

    rm -rf "$build"
    meson setup "$build" "$src" \
        --cross-file "$MESON_CROSS" \
        --prefix=/usr \
        --sysconfdir=/etc \
        --localstatedir=/var \
        --buildtype=release \
        "$@"

    ninja -C "$build" -j"$JOBS"
    if command -v fakeroot >/dev/null 2>&1; then
        fakeroot env DESTDIR="$SYSROOT" ninja -C "$build" install
    else
        DESTDIR="$SYSROOT" ninja -C "$build" install
    fi
}

build_libcap() {
    local src
    src="$(get_source libcap-2.78.tar.xz)"

    cd "$src"

    make -j"$JOBS" \
        prefix=/usr \
        lib=lib \
        PAM_CAP=no \
        CC="$CC" \
        AR="$AR" \
        RANLIB="$RANLIB"

    make \
        prefix=/usr \
        lib=lib \
        PAM_CAP=no \
        DESTDIR="$SYSROOT" \
        install
}

echo "Building system utilities"

build_libcap

build_autotools "attr-2.6.0.tar.gz"

build_autotools "acl-2.4.0.tar.xz"

build_autotools "libpipeline-1.5.8.tar.gz"

build_autotools "procps-ng-4.0.7.tar.xz" \
    --disable-kill

build_autotools "kmod-34.3.tar.xz" \
    --with-zlib \
    --with-xz \
    --with-zstd \
    --disable-manpages

build_autotools "shadow-4.20.3.tar.xz" \
    --sysconfdir=/etc \
    --with-group-name-max-length=32 \
    --disable-logind

build_autotools "psmisc-23.7.tar.xz"

build_autotools "psmisc-23.7.tar.xz"

build_autotools "util-linux-2.42.4.tar.xz" \
    --libdir=/usr/lib \
    --disable-chfn-chsh \
    --disable-login \
    --disable-nologin \
    --disable-su \
    --disable-setpriv \
    --disable-runuser \
    --disable-pylibmount \
    --disable-irqtop \
    --without-python \
    --without-systemd \
    --without-systemdsystemunitdir

build_autotools "e2fsprogs-1.47.4.tar.gz" \
    --enable-elf-shlibs \
    --disable-fsck \
    --disable-libblkid \
    --disable-libuuid

build_autotools "inetutils-2.8.tar.gz" \
    --with-path-procnet-dev=/proc/net/dev \
    --disable-logger \
    --disable-whois \
    --disable-rcp \
    --disable-rexec \
    --disable-rlogin \
    --disable-rsh

build_autotools "curl-8.23.0.tar.xz" \
    --with-openssl \
    --without-libpsl \
    --with-ca-path=/etc/ssl/certs

build_autotools "wget-1.25.0.tar.gz" \
    --with-ssl=openssl \
    CPPFLAGS="-DOPENSSL_NO_SSL3 -DOPENSSL_NO_SSL3_METHOD"

build_autotools "openssh-10.6p2.tar.gz" \
    --with-privsep-path=/var/lib/sshd \
    --with-default-path=/usr/bin \
    --with-superuser-path=/usr/sbin:/usr/bin \
    --with-pid-dir=/run \
    --disable-strip

echo
echo "Building iproute2"

IPROUTE="$(get_source iproute2-7.3.0.tar.xz)"

cd "$IPROUTE"

make -j"$JOBS" \
    CC="$CC" \
    AR="$AR" \
    DESTDIR="$SYSROOT" \
    SBINDIR=/usr/sbin \
    LIBDIR=/usr/lib

make \
    CC="$CC" \
    AR="$AR" \
    DESTDIR="$SYSROOT" \
    SBINDIR=/usr/sbin \
    LIBDIR=/usr/lib \
    install

echo
echo "Building dhcpcd"

DHCPCD="$(get_source dhcpcd-10.5.3.tar.xz)"

cd "$DHCPCD"

./configure \
    --target="$TARGET" \
    --prefix=/usr \
    --sysconfdir=/etc \
    --sbindir=/usr/sbin \
    --dbdir=/var/lib/dhcpcd \
    --rundir=/run/dhcpcd \
    --disable-privsep

make -j"$JOBS"
make DESTDIR="$SYSROOT" install

echo
echo "Building git"

GIT="$(get_source git-2.41.0.tar.xz)"

cd "$GIT"

ac_cv_fread_reads_directories=yes \
ac_cv_snprintf_returns_bogus=no \
ac_cv_iconv_omits_bom=no \
CFLAGS="-O2 -std=gnu17" \
./configure \
    --build="$(gcc -dumpmachine)" \
    --host="$TARGET" \
    --prefix=/usr \
    --with-openssl \
    --with-curl \
    --with-expat \
    --without-tcltk

make -j"$JOBS" \
    CC="$CC" \
    AR="$AR" \
    CFLAGS="-O2 -std=gnu17" \
    NO_GETTEXT=1

make \
    CC="$CC" \
    AR="$AR" \
    CFLAGS="-O2 -std=gnu17" \
    NO_GETTEXT=1 \
    DESTDIR="$SYSROOT" \
    install

echo
echo "Building dbus"

build_autotools "dbus-1.16.2.tar.xz" \
    --disable-static \
    --disable-tests \
    --disable-doxygen-docs \
    --disable-xml-docs \
    --with-system-socket=/run/dbus/system_bus_socket \
    --without-x

echo
echo "Building systemd"

build_meson "systemd-262.1.tar.gz" \
    -Dmode=release \
    -Dfirstboot=false \
    -Dinstall-tests=false \
    -Dldconfig=false \
    -Dman=disabled \
    -Dhtml=disabled \
    -Dhomed=disabled \
    -Duserdb=false \
    -Dsysusers=true \
    -Dtmpfiles=true \
    -Dnetworkd=true \
    -Dresolved=true \
    -Ddefault-dnssec=no \
    -Drpmmacrosdir=no \
    -Ddocdir=/usr/share/doc/systemd \
    -Dpam=disabled \
    -Dseccomp=disabled \
    -Dselinux=disabled \
    -Dapparmor=disabled \
    -Daudit=disabled \
    -Delfutils=disabled \
    -Dlibcryptsetup=disabled \
    -Dlibcurl=disabled \
    -Dopenssl=enabled \
    -Dzstd=enabled \
    -Dxz=enabled \
    -Dzlib=enabled \
    -Dbzip2=disabled \
    -Dlz4=disabled \
    -Dblkid=enabled \
    -Dkmod=enabled \
    -Dacl=enabled \
    -Ddbus=enabled

echo
echo "Building NetworkManager (nmtui) dependencies"

build_autotools "libnl-3.12.0.tar.gz" \
    --disable-static

build_autotools "libndp-1.9.tar.gz" \
    --disable-static

SLANG="$(get_source slang-2.3.3.tar.bz2)"
mkdir -p "$BUILD/utilities/slang-2.3.3"
cd "$BUILD/utilities/slang-2.3.3"
"$SLANG/configure" \
    --build="$(gcc -dumpmachine)" \
    --host="$TARGET" \
    --prefix=/usr \
    --sysconfdir=/etc
make -j1
make DESTDIR="$SYSROOT" install

build_autotools "popt-1.19.tar.gz" \
    --disable-static

build_autotools "newt-0.52.25.tar.gz" \
    --without-python \
    --without-tcl

build_meson "glib-2.84.2.tar.xz" \
    -Dtests=false \
    -Dman-pages=disabled \
    -Ddocumentation=false \
    -Dintrospection=disabled \
    -Dselinux=disabled

echo
echo "Building NetworkManager (nmtui)"

build_meson "NetworkManager-1.58.1.tar.xz" \
    -Dnmtui=true \
    -Dnmcli=true \
    -Dsystemd_journal=true \
    -Dsystemdsystemunitdir=/usr/lib/systemd/system \
    -Dudev_dir=/usr/lib/udev \
    -Ddbus_conf_dir=/usr/share/dbus-1/system.d \
    -Dlibaudit=no \
    -Dlibpsl=false \
    -Dmodem_manager=false \
    -Dppp=false \
    -Dselinux=false \
    -Dintrospection=false \
    -Ddocs=false \
    -Dtests=no \
    -Dovs=false \
    -Dqt=false \
    -Dnm_cloud_setup=false \
    -Dpolkit=false \
    -Dsession_tracking=systemd

echo
echo "Installing iana-etc"

IANA="$(get_source iana-etc-20261015.tar.gz)"

cd "$IANA"

install -D -m 0644 protocols "$SYSROOT/etc/protocols"
install -D -m 0644 services "$SYSROOT/etc/services"

MANPAGES="$(get_source man-pages-6.20.tar.xz)"

for dir in "$MANPAGES"/man[0-9]*; do
    name="$(basename "$dir")"
    install -d "$SYSROOT/usr/share/man/$name"
    for page in "$dir"/*; do
        install -m 0644 "$page" "$SYSROOT/usr/share/man/$name/"
    done
done

build_autotools "texinfo-7.3.tar.xz"

build_autotools "man-db-2.13.1.tar.xz" \
    --disable-setuid \
    --disable-manual

VIM="$(get_source vim-9.2.1225.tar.gz)"

cd "$VIM/src"

./configure \
    --build="$(gcc -dumpmachine)" \
    --host="$TARGET" \
    --prefix=/usr \
    --with-features=huge \
    --enable-multibyte \
    --disable-gui \
    --without-x

make -j"$JOBS" \
    CC="$CC" \
    STRIP="$STRIP"

make DESTDIR="$SYSROOT" install

GRUB="$(get_source grub-2.16.tar.xz)"

mkdir -p "$BUILD/utilities/grub"
cd "$BUILD/utilities/grub"

"$GRUB/configure" \
    --build="$(gcc -dumpmachine)" \
    --host="$TARGET" \
    --target=x86_64 \
    --prefix=/usr \
    --disable-werror \
    --disable-nls

make -j"$JOBS"
make DESTDIR="$SYSROOT" install
