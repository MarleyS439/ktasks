#!/usr/bin/env bash
set -euo pipefail

# Rebuild libical without Berkeley DB and install it over the MSYS2 package.
#
# MSYS2's libical links libicalss to Berkeley DB 6 (AGPL-3.0), which would then
# have to ship in the Windows bundle. KTasks does not use libical's Berkeley DB
# storage, so the same libical version is rebuilt here with that support turned
# off, following MSYS2's own recipe (mingw-w64-libical, including its Windows
# patch). The result is still libical under MPL-2.0 OR LGPL-2.1-only.

ver=$(pacman -Q mingw-w64-ucrt-x86_64-libical | awk '{print $2}' | cut -d- -f1)
case "$ver" in
    3.0.20) sha256=e73de92f5a6ce84c1b00306446b290a2b08cdf0a80988eca0a2c9d5c3510b4c2 ;;
    *) echo "ERROR: no checksum for libical $ver; add it to $0" >&2; exit 1 ;;
esac
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo "Building libical ${ver} without Berkeley DB for MSYS2 UCRT64..."
curl -fsSL "https://github.com/libical/libical/releases/download/v${ver}/libical-${ver}.tar.gz" -o "$work/libical.tar.gz"
echo "${sha256}  $work/libical.tar.gz" | sha256sum -c -
tar --exclude=ReadMe.md -xzf "$work/libical.tar.gz" -C "$work"
src="$work/libical-${ver}"
patch -d "$src" -p1 -i "$here/libical-win.patch"

MSYS2_ARG_CONV_EXCL="-DCMAKE_INSTALL_PREFIX=" \
cmake -S "$src" -B "$work/build" -G Ninja -Wno-dev \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$(cygpath -m /ucrt64)" \
    -DCMAKE_SKIP_RPATH=ON \
    -DCMAKE_DISABLE_FIND_PACKAGE_BerkeleyDB=ON \
    -DGOBJECT_INTROSPECTION=OFF \
    -DICAL_GLIB=OFF \
    -DICAL_BUILD_DOCS=OFF \
    -DENABLE_GTK_DOC=OFF \
    -DLIBICAL_BUILD_TESTING=OFF
cmake --build "$work/build" -j"$(nproc)"
cmake --install "$work/build"

# Fail here, not in the bundle, if Berkeley DB is still linked.
if objdump -p /ucrt64/bin/libicalss.dll | grep -qi "DLL Name: libdb"; then
    echo "ERROR: libicalss.dll still links Berkeley DB" >&2
    exit 1
fi
echo "libical ${ver} installed without Berkeley DB."
