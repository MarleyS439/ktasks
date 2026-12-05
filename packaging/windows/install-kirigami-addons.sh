#!/usr/bin/env bash
set -euo pipefail

# Rebuild Kirigami Addons without its few GPL-only files and install it over
# the MSYS2 package.
#
# Kirigami Addons is LGPL, but six QML files in it are GPL-2.0-or-later
# (RadioSelector and its button and Material style, FormRadioSelectorDelegate
# and the mobile ConfigMobilePage). They are compiled into the plugins that
# KTasks loads, although KTasks never uses them. The same version is rebuilt
# here, following MSYS2's recipe (mingw-w64-kirigami-addons), with those files
# removed and the three LGPL places that mention them adjusted. The result is
# LGPL only; this script is the source of the changes.

ver=$(pacman -Q mingw-w64-ucrt-x86_64-kirigami-addons | awk '{print $2}' | cut -d- -f1)
case "$ver" in
    1.16.2) sha256=71e5c4dcadfb73547450bae0f8bfe3688832045aa7a84e5b9027fe9d810a9673 ;;
    *) echo "ERROR: no checksum for Kirigami Addons $ver; add it to $0" >&2; exit 1 ;;
esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo "Building Kirigami Addons ${ver} without its GPL-only files..."
curl -fsSL "https://download.kde.org/stable/kirigami-addons/kirigami-addons-${ver}.tar.xz" -o "$work/ka.tar.xz"
echo "${sha256}  $work/ka.tar.xz" | sha256sum -c -
tar -xJf "$work/ka.tar.xz" -C "$work"
src="$work/kirigami-addons-${ver}"

python3 - "$src" << 'PYEOF'
import pathlib, sys

src = pathlib.Path(sys.argv[1])
GPL_FILES = [
    "src/components/RadioSelector.qml",
    "src/components/styles/Material/RadioSelector.qml",
    "src/components/templates/RadioSelector.qml",
    "src/components/templates/private/RadioSelectorButton.qml",
    "src/formcard/FormRadioSelectorDelegate.qml",
    "src/settings/private/ConfigMobilePage.qml",
]
EDITS = {
    "src/components/CMakeLists.txt": [("    RadioSelector.qml\n", ""), ("    styles/Material/RadioSelector.qml\n", "")],
    "src/components/templates/CMakeLists.txt": [
        ("    RadioSelector.qml\n", ""),
        ("ecm_target_qml_sources(componentstemplatesplugin PRIVATE PATH private SOURCES\n"
         "    private/RadioSelectorButton.qml\n)\n\n", "")],
    "src/formcard/CMakeLists.txt": [("    FormRadioSelectorDelegate.qml\n", "")],
    "src/settings/private/CMakeLists.txt": [("    ConfigMobilePage.qml\n", "")],
    "src/components/componentsplugin.cpp": [
        ('    qmlRegisterType(root.resolved(QUrl(prefix + u"RadioSelector.qml"_s)), uri, 1, 0, "RadioSelector");\n', "")],
    "src/components/FloatingToolBar.qml": [("contentItem instanceof Templates.RadioSelector", "false")],
    "src/components/styles/Material/FloatingToolBar.qml": [("contentItem instanceof Templates.RadioSelector", "false")],
    "src/settings/private/ConfigurationSearch.qml": [(
        '''            || Helper.matches(pattern, item.explanation ?? "")
            || (item instanceof FormCard.FormRadioSelectorDelegate
                && item.actions.some(action => Helper.matches(pattern, action.text)));''',
        '''            || Helper.matches(pattern, item.explanation ?? "");''')],
}
for name in GPL_FILES:
    path = src / name
    if "GPL-2.0-or-later" not in path.read_text(encoding="utf-8"):
        sys.exit(f"ERROR: {name} is no longer GPL-2.0-or-later; review this script")
    path.unlink()
for name, pairs in EDITS.items():
    path = src / name
    text = path.read_text(encoding="utf-8")
    for old, new in pairs:
        if text.count(old) != 1:
            sys.exit(f"ERROR: unexpected content in {name}; review this script")
        text = text.replace(old, new)
    path.write_text(text, encoding="utf-8")
left = [str(p.relative_to(src)) for p in (src / "src").rglob("*")
        if p.is_file() and p.suffix in (".qml", ".cpp", ".h", ".js")
        and "SPDX-License-Identifier: GPL" in p.read_text(encoding="utf-8", errors="ignore")]
if left:
    sys.exit("ERROR: GPL-only files left: " + " ".join(left))
print(f"Removed {len(GPL_FILES)} GPL-only files")
PYEOF

MSYS2_ARG_CONV_EXCL="-DCMAKE_INSTALL_PREFIX=" \
cmake -S "$src" -B "$work/build" -G Ninja -Wno-author \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$(cygpath -m /ucrt64)" \
    -DKDE_INSTALL_LIBDIR=lib \
    -DKDE_INSTALL_QMLDIR=share/qt6/qml \
    -DKDE_INSTALL_QTPLUGINDIR=share/qt6/plugins \
    -DBUILD_QCH=OFF \
    -DBUILD_TESTING=OFF
cmake --build "$work/build" -j"$(nproc)"
cmake --install "$work/build"

# The MSYS2 package's copies of the removed files are still installed.
qml=/ucrt64/share/qt6/qml/org/kde/kirigamiaddons
rm -fv "$qml"/components/RadioSelector.qml "$qml"/components/styles/Material/RadioSelector.qml \
    "$qml"/components/templates/RadioSelector.qml "$qml"/components/templates/private/RadioSelectorButton.qml \
    "$qml"/formcard/FormRadioSelectorDelegate.qml "$qml"/settings/private/ConfigMobilePage.qml
echo "Kirigami Addons ${ver} installed without GPL-only files."
