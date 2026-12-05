#!/usr/bin/env bash
set -euo pipefail

# Assemble a self-contained portable Windows x86_64 bundle of KTasks from an
# MSYS2 UCRT64 CMake build directory and verify standalone launch with isolated PATH.
SRC_DIR="${1:?Usage: package.sh <source-dir> <build-dir> <out-dir> <version>}"
BUILD_DIR="${2:?}"
OUT_DIR="${3:?}"
PKG_VER="${4:?}"

BUNDLE_NAME="ktasks-${PKG_VER}-windows-x86_64"
PKG_DIR="${OUT_DIR}/${BUNDLE_NAME}"
STAGE_DIR=$(mktemp -d)
trap 'rm -rf "$STAGE_DIR"' EXIT

rm -rf "$PKG_DIR"
mkdir -p "$PKG_DIR" "$PKG_DIR/plugins" "$PKG_DIR/qml" "$PKG_DIR/data" "$PKG_DIR/translations"

cmake --install "$BUILD_DIR" --prefix "$STAGE_DIR"

cp -v "$STAGE_DIR/bin/ktasks.exe" "$PKG_DIR/ktasks.exe"
cp -v "$SRC_DIR/LICENSE" "$PKG_DIR/LICENSE.txt"
cp -v "$SRC_DIR/THIRD-PARTY-NOTICES.md" "$PKG_DIR/THIRD-PARTY-NOTICES.md"

# On Windows KDE installs data files (KTasks' own translations, its notifyrc)
# under bin/data, not share. Qt looks for GenericDataLocation files in
# <exe dir>/data, which is where KI18n and KNotifications search.
mkdir -p "$PKG_DIR/data/locale"
for datadir in "$STAGE_DIR/bin/data" "$STAGE_DIR/share"; do
    if [[ -d "$datadir/locale" ]]; then
        cp -a "$datadir/locale/." "$PKG_DIR/data/locale/"
    fi
    if [[ -d "$datadir/knotifications6" ]]; then
        mkdir -p "$PKG_DIR/data/knotifications6"
        cp -a "$datadir/knotifications6/." "$PKG_DIR/data/knotifications6/"
    fi
done
# Translations of the KDE Frameworks themselves (Kirigami, KI18n, ...) live in
# the same place of the MSYS2 prefix.
if [[ -d /ucrt64/bin/data/locale ]]; then
    cp -an /ucrt64/bin/data/locale/. "$PKG_DIR/data/locale/"
fi
test -f "$PKG_DIR/data/locale/pt_BR/LC_MESSAGES/ktasks.mo" || { echo "ERROR: ktasks.mo missing from bundle" >&2; exit 1; }
test -f "$PKG_DIR/data/knotifications6/ktasks.notifyrc" || { echo "ERROR: ktasks.notifyrc missing from bundle" >&2; exit 1; }

# Copy Breeze compiled icon resource so KIconTheme::initTheme() finds all app/UI icons
if [[ -f /ucrt64/bin/data/icontheme.rcc ]]; then
    cp -v /ucrt64/bin/data/icontheme.rcc "$PKG_DIR/data/icontheme.rcc"
fi
if [[ -f /ucrt64/bin/data/icons/breeze/breeze-icons.rcc ]]; then
    mkdir -p "$PKG_DIR/data/icons/breeze"
    cp -v /ucrt64/bin/data/icons/breeze/breeze-icons.rcc "$PKG_DIR/data/icons/breeze/breeze-icons.rcc"
fi

# Run windeployqt if present, deploying plugins into plugins/ and QML imports cleanly
WINDEPLOYQT=$(command -v windeployqt6 || command -v windeployqt-qt6 || true)
if [[ -n "$WINDEPLOYQT" ]]; then
    "$WINDEPLOYQT" \
        --release \
        --no-compiler-runtime \
        --plugindir "$(cygpath -w "$PKG_DIR/plugins")" \
        --qmldir "$(cygpath -w "$SRC_DIR/src/app/qml")" \
        "$(cygpath -w "$PKG_DIR/ktasks.exe")" || true
fi

# Move any QML dirs placed at PKG_DIR root by windeployqt into qml/
for d in Qt QtQml QtQuick; do
    if [[ -d "$PKG_DIR/$d" ]]; then
        cp -a "$PKG_DIR/$d" "$PKG_DIR/qml/"
        rm -rf "$PKG_DIR/$d"
    fi
done

# Ensure Qt plugins needed at runtime are present
QT_PLUGINS=$(qtpaths6 --query QT_INSTALL_PLUGINS)
QT_PLUGINS_UNIX=$(cygpath -u "$QT_PLUGINS")
for sub in platforms styles sqldrivers tls networkinformation iconengines imageformats multimedia kiconthemes6 kf6; do
    if [[ -d "$QT_PLUGINS_UNIX/$sub" ]]; then
        mkdir -p "$PKG_DIR/plugins/$sub"
        cp -a "$QT_PLUGINS_UNIX/$sub/." "$PKG_DIR/plugins/$sub/"
    fi
done

# The completion sound only needs an audio output: prefer Qt's native Windows
# media backend, which avoids bundling FFmpeg, when MSYS2 ships it.
if [[ -f "$PKG_DIR/plugins/multimedia/windowsmediaplugin.dll" ]]; then
    rm -f "$PKG_DIR/plugins/multimedia/ffmpegmediaplugin.dll"
fi
if ! ls "$PKG_DIR/plugins/multimedia/"*.dll >/dev/null 2>&1; then
    echo "ERROR: no Qt Multimedia backend plugin in the bundle" >&2
    exit 1
fi

# Remove debug plugin DLLs if any (*d.dll when non-debug exists) to save space cleanly
find "$PKG_DIR/plugins" -type f -name "*.a" -delete 2>/dev/null || true

# Ensure all Qt6 & KDE QML modules required by KTasks are included
QT_QML=$(qtpaths6 --query QT_INSTALL_QML)
QT_QML_UNIX=$(cygpath -u "$QT_QML")
for mod in QtQml QtQuick; do
    if [[ -d "$QT_QML_UNIX/$mod" ]]; then
        mkdir -p "$PKG_DIR/qml/$mod"
        cp -a "$QT_QML_UNIX/$mod/." "$PKG_DIR/qml/$mod/"
    fi
done
for kmod in kirigami kirigamiaddons desktop qqc2desktopstyle kquickcontrolsaddons breeze sonnet config coreaddons i18n; do
    if [[ -d "$QT_QML_UNIX/org/kde/$kmod" ]]; then
        mkdir -p "$PKG_DIR/qml/org/kde/$kmod"
        cp -a "$QT_QML_UNIX/org/kde/$kmod/." "$PKG_DIR/qml/org/kde/$kmod/"
    fi
done
# Strip static libs / pdb / debug files from QML modules
find "$PKG_DIR/qml" -type f \( -name "*.a" -o -name "*.prl" -o -name "*.pdb" \) -delete 2>/dev/null || true

# Write qt.conf so Qt locates bundled plugins, QML modules, and translations relative to ktasks.exe
cat > "$PKG_DIR/qt.conf" << 'EOF'
[Paths]
Prefix = .
Plugins = plugins
QmlImports = qml
Qml2Imports = qml
Translations = translations
EOF

# Recursively resolve every MinGW/UCRT64 PE DLL dependency using objdump
PKG_DIR_WIN="$(cygpath -w "$PKG_DIR")" UCRT_BIN_WIN="$(cygpath -w /ucrt64/bin)" python3 - << 'PYEOF'
import os, re, shutil, subprocess
from collections import deque

pkg_dir = os.environ["PKG_DIR_WIN"]
ucrt_bin = os.environ["UCRT_BIN_WIN"]
ucrt_map = {f.lower(): f for f in os.listdir(ucrt_bin) if f.lower().endswith(".dll")}

# Libraries loaded at run time (not import-table dependencies): Qt's OpenSSL
# TLS backend loads libssl/libcrypto by name.
for name in list(ucrt_map.values()):
    low = name.lower()
    if re.match(r"lib(ssl|crypto)-\d+(-x64)?\.dll$", low):
        dst = os.path.join(pkg_dir, name)
        if not os.path.exists(dst):
            shutil.copy2(os.path.join(ucrt_bin, name), dst)

queue = deque()
for root, _, files in os.walk(pkg_dir):
    for fn in files:
        if fn.lower().endswith((".exe", ".dll")):
            queue.append(os.path.join(root, fn))

seen_bins = set()
copied = 0
dll_re = re.compile(r"DLL Name:\s+(\S+)")

while queue:
    path = queue.popleft()
    if path in seen_bins:
        continue
    seen_bins.add(path)
    out = subprocess.check_output(["objdump", "-p", path], text=True, errors="ignore")
    for m in dll_re.finditer(out):
        dep_low = m.group(1).lower()
        if dep_low in ucrt_map:
            real_name = ucrt_map[dep_low]
            dst = os.path.join(pkg_dir, real_name)
            if not os.path.exists(dst):
                shutil.copy2(os.path.join(ucrt_bin, real_name), dst)
                copied += 1
                queue.append(dst)

print(f"Resolved and copied {copied} UCRT64 runtime DLLs")
PYEOF

# Drop DLLs that nothing in the bundle loads. windeployqt also deploys the
# dependencies of plugins removed above (FFmpeg and its codecs, among them
# GPL-only ones such as x264, x265 and Xvid); they are never loaded.
# OpenSSL stays: Qt's TLS backend loads it by name, not through an import.
PKG_DIR_WIN="$(cygpath -w "$PKG_DIR")" python3 - << 'PYEOF'
import os, re, subprocess

pkg_dir = os.environ["PKG_DIR_WIN"]
dll_re = re.compile(r"DLL Name:\s+(\S+)")
imports, top = {}, {}
for root, _, files in os.walk(pkg_dir):
    for fn in files:
        if fn.lower().endswith((".exe", ".dll")):
            path = os.path.join(root, fn)
            out = subprocess.check_output(["objdump", "-p", path], text=True, errors="ignore",
                                          env=dict(os.environ, LC_ALL="C"))
            imports[path] = [m.group(1).lower() for m in dll_re.finditer(out)]
            if root == pkg_dir:
                top[fn.lower()] = path
needed = set()
stack = [p for p in imports if os.path.dirname(p) != pkg_dir or p.lower().endswith(".exe")]
stack += [p for name, p in top.items() if re.match(r"lib(ssl|crypto)-\d+(-x64)?\.dll$", name)]
while stack:
    path = stack.pop()
    if path in needed:
        continue
    needed.add(path)
    stack += [top[d] for d in imports.get(path, []) if d in top]
removed = sorted(os.path.basename(p) for p in top.values() if p not in needed)
for name in removed:
    os.remove(os.path.join(pkg_dir, name))
print(f"Removed {len(removed)} DLLs that nothing loads: {' '.join(removed)}")
PYEOF

# License texts of the bundled third-party libraries (Qt and KDE Frameworks
# under the LGPL, OpenSSL under Apache-2.0, ...). pacman says which MSYS2
# package owns each bundled file; that package's license folder is copied to
# licenses/. Best effort: this step never fails the build.
mkdir -p "$PKG_DIR/licenses"
# The KDE packages from MSYS2 do not install their license texts: ship the
# LGPL texts (LGPL-3.0 is a set of additions to the GPL-3.0, so that text too).
cp -a "$SRC_DIR/packaging/windows/lgpl-texts" "$PKG_DIR/licenses/LGPL-texts"
{
    for f in "$PKG_DIR"/*.dll; do
        if [[ -e "$f" ]]; then echo "/ucrt64/bin/$(basename "$f")"; fi
    done
    for d in "$PKG_DIR"/plugins/*/; do
        if [[ -d "$d" ]]; then echo "$QT_PLUGINS_UNIX/$(basename "$d")"; fi
    done
    for d in "$PKG_DIR"/qml/Qt*/ "$PKG_DIR"/qml/org/kde/*/; do
        if [[ -d "$d" ]]; then echo "$QT_QML_UNIX/${d#"$PKG_DIR"/qml/}"; fi
    done
} | while read -r path; do
    LC_ALL=C pacman -Qqo "$path" 2>/dev/null || true
done | sort -u > "$STAGE_DIR/bundled-packages.txt"

{
    echo "KTasks is proprietary software (LICENSE.txt). It is free to use, but it may not"
    echo "be modified or redistributed; see LICENSE.txt and THIRD-PARTY-NOTICES.md."
    echo "This bundle also contains the following third-party packages from MSYS2,"
    echo "each under its own license. License texts are in the licenses folder."
    echo
} > "$PKG_DIR/THIRD-PARTY-LICENSES.txt"
while read -r pkg; do
    [[ -n "$pkg" ]] || continue
    name="${pkg#mingw-w64-ucrt-x86_64-}"
    license=$(LC_ALL=C pacman -Qi "$pkg" 2>/dev/null | sed -n 's/^Licenses *: *//p')
    echo "$name: ${license:-unknown}" >> "$PKG_DIR/THIRD-PARTY-LICENSES.txt"
    for dir in "/ucrt64/share/licenses/$name" "/ucrt64/share/licenses/$pkg"; do
        if [[ -d "$dir" ]]; then
            mkdir -p "$PKG_DIR/licenses/$name"
            cp -a "$dir/." "$PKG_DIR/licenses/$name/" || true
            break
        fi
    done
done < "$STAGE_DIR/bundled-packages.txt"
echo "Third-party packages listed in THIRD-PARTY-LICENSES.txt: $(wc -l < "$STAGE_DIR/bundled-packages.txt")"

# KTasks is proprietary: the bundle may not contain anything whose only
# license is the GPL or the AGPL. LGPL, permissive licenses, dual licenses
# with a non-GPL choice and the GCC runtime exception are fine.
# Packages whose license mixes GPL parts with the library we ship: allowed only
# while the bundle holds exactly these files from them (all LGPL or permissive).
declare -A MIXED_OK=(
    [mingw-w64-ucrt-x86_64-gettext-runtime]="libintl-8.dll"   # LGPL-2.1+; GPL: gettext tools
    [mingw-w64-ucrt-x86_64-libiconv]="libiconv-2.dll"         # LGPL-2.1+; GPL: documentation
    [mingw-w64-ucrt-x86_64-xz]="liblzma-5.dll"                # 0BSD; GPL: xzgrep and other scripts
)
bad=""
while read -r pkg; do
    [[ -n "$pkg" ]] || continue
    license=$(LC_ALL=C pacman -Qi "$pkg" 2>/dev/null | sed -n 's/^Licenses *: *//p')
    if [[ -n "${MIXED_OK[$pkg]:-}" ]]; then
        shipped=$(for f in "$PKG_DIR"/*.dll; do
            if [[ "$(LC_ALL=C pacman -Qqo "/ucrt64/bin/$(basename "$f")" 2>/dev/null || true)" == "$pkg" ]]; then
                basename "$f"
            fi
        done | sort | tr '\n' ' ' | sed 's/ $//')
        [[ "$shipped" == "${MIXED_OK[$pkg]}" ]] && continue
        bad="$bad
  $pkg: $license (bundled: $shipped; allowed: ${MIXED_OK[$pkg]})"
        continue
    fi
    if ! python3 -c '
import re, sys
expr = sys.argv[1].replace("spdx:", "")
def ok(choice):
    # GCC runtime libraries carry the GCC runtime exception; Qt packages are
    # LGPL-3.0 for the libraries, their GPL parts are tools that are not shipped.
    return ("GCC-exception" in choice or choice.startswith("LGPL")
            or not re.search(r"(^|[^L])A?GPL", choice))
sys.exit(0 if any(ok(c) for c in re.split(r"\s+OR\s+", expr)) else 1)
' "$license"; then
        bad="$bad
  $pkg: $license"
    fi
done < "$STAGE_DIR/bundled-packages.txt"
if [[ -n "$bad" ]]; then
    echo "ERROR: GPL/AGPL-only packages in the bundle:$bad" >&2
    exit 1
fi
echo "License check: no GPL-only or AGPL-only package in the bundle."

# Same check per file, for QML and JavaScript shipped as source.
gpl_files=$(grep -rlE "SPDX-License-Identifier: *A?GPL" "$PKG_DIR" --include='*.qml' --include='*.js' --include='*.mjs' 2>/dev/null || true)
if [[ -n "$gpl_files" ]]; then
    echo "ERROR: GPL-only files in the bundle:" >&2
    echo "$gpl_files" >&2
    exit 1
fi
echo "License check: no GPL-only QML or JavaScript file in the bundle."

# Smoke-test the portable bundle with MSYS2 removed from PATH to prove
# standalone execution, once per section of the window. The application writes
# ktasks.log next to its database on Windows; any QML error fails the build.
smoke_failed=0
for section in summary tasks routine matrix journal insights settings; do
    SMOKE_DATA=$(mktemp -d)
    SMOKE_IMG="${SMOKE_DATA}/smoke.png"
    SMOKE_DATA_WIN=$(cygpath -w "$SMOKE_DATA")
    SMOKE_IMG_WIN=$(cygpath -w "$SMOKE_IMG")
    echo "Running isolated Windows portable bundle smoke test: $section"
    env -i \
        SYSTEMROOT="${SYSTEMROOT:-C:\\Windows}" \
        WINDIR="${WINDIR:-C:\\Windows}" \
        TEMP="$SMOKE_DATA_WIN" \
        TMP="$SMOKE_DATA_WIN" \
        LOCALAPPDATA="$SMOKE_DATA_WIN" \
        APPDATA="$SMOKE_DATA_WIN" \
        PATH="/c/Windows/System32:/c/Windows" \
        QT_QPA_PLATFORM="offscreen" \
        KTASKS_DATA_DIR="$SMOKE_DATA_WIN" \
        KTASKS_SHOW="$section" \
        KTASKS_SCREENSHOT="$SMOKE_IMG_WIN" \
        KTASKS_SCREENSHOT_DELAY="3000" \
        "$PKG_DIR/ktasks.exe" || smoke_failed=1
    if [[ ! -s "$SMOKE_IMG" ]]; then
        echo "ERROR: no screenshot for section $section" >&2
        smoke_failed=1
    fi
    if [[ -f "$SMOKE_DATA/ktasks.log" ]]; then
        echo "---- ktasks.log ($section) ----"
        cat "$SMOKE_DATA/ktasks.log"
        # KTasks' own QML, or a module/library missing from the bundle.
        # (Warnings inside Kirigami itself are not ours to fix.)
        if grep -E 'qrc:/qt/qml/app/ktasks/|is not installed|is not a type|module "[^"]*" .*not found|Cannot load library|failed to load' "$SMOKE_DATA/ktasks.log"; then
            echo "ERROR: QML problems in section $section" >&2
            smoke_failed=1
        fi
    else
        echo "ERROR: ktasks.log was not written" >&2
        smoke_failed=1
    fi
    rm -rf "$SMOKE_DATA"
done
if [[ "$smoke_failed" != 0 ]]; then
    exit 1
fi

# Pack final portable zip
(cd "$OUT_DIR" && if command -v 7z >/dev/null 2>&1; then
    7z a -tzip -mx=9 "${BUNDLE_NAME}.zip" "${BUNDLE_NAME}" >/dev/null
else
    python3 -c "
import zipfile, os
zip_path = '${BUNDLE_NAME}.zip'
base = '${BUNDLE_NAME}'
with zipfile.ZipFile(zip_path, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
    for r, _, fs in os.walk(base):
        for f in fs:
            p = os.path.join(r, f)
            zf.write(p, p)
"
fi)
ls -lh "${OUT_DIR}/${BUNDLE_NAME}.zip"
