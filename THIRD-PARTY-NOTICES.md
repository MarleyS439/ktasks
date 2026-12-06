# Third-party notices

KTasks is proprietary software (see [LICENSE](LICENSE)). It uses the third-party components below,
which remain under their own licenses. The KTasks license does not change the rights those licenses
grant for those components.

On Linux (Arch package, Flatpak and builds from source), these components come from your distribution
or from the KDE Flatpak runtime and are not included in KTasks. The Windows package includes copies of
them, unmodified, next to `ktasks.exe`; `THIRD-PARTY-LICENSES.txt` lists each one with its license, and
the `licenses` folder holds their license texts (the LGPL texts, for the KDE libraries, are in
`licenses/LGPL-texts`).

| Component | License | Source and license text |
| --- | --- | --- |
| Qt 6 (Core, Gui, Widgets, Qml, Quick, QuickControls2, Sql, Network, Multimedia, PrintSupport, DBus) | LGPL-3.0-only | <https://www.qt.io/licensing/open-source-lgpl-obligations> |
| KDE Frameworks (KConfig, KCoreAddons, KI18n, KNotifications, KCalendarCore and others) | LGPL-2.0-only OR LGPL-3.0-only | <https://invent.kde.org/frameworks> |
| Kirigami | LGPL-2.0-only OR LGPL-3.0-only | <https://invent.kde.org/frameworks/kirigami> |
| Kirigami Addons | LGPL-2.0-or-later (see below for Windows) | <https://invent.kde.org/libraries/kirigami-addons> |
| Breeze icons | LGPL-3.0-or-later | <https://invent.kde.org/frameworks/breeze-icons> |
| libical | MPL-2.0 OR LGPL-2.1-only | <https://github.com/libical/libical> |
| QtKeychain | BSD-3-Clause | <https://github.com/frankosterfeld/qtkeychain> |
| OpenSSL | Apache-2.0 | <https://www.openssl.org/source/license.html> |
| Akonadi (optional, Linux only) | LGPL-2.0-or-later | <https://invent.kde.org/pim/akonadi> |

**Your rights under the LGPL.** The components above under the GNU Lesser General Public License are
used as shared libraries, unmodified. You may replace them with other compatible versions, including
versions you have modified (in the Windows package, by replacing the corresponding DLL files), and the
KTasks license does not forbid the reverse engineering needed to debug such modifications. The full
license texts are at <https://www.gnu.org/licenses/lgpl-3.0.html> and
<https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html>, and the source code of each component is at
the addresses above or, for the exact Windows builds, in the MSYS2 project
(<https://github.com/msys2/MINGW-packages>).

**libical on Windows.** The Windows package uses libical built from the official 3.0.20 source with
MSYS2's recipe and patch, with Berkeley DB storage turned off (`packaging/windows/install-libical.sh`).

**Kirigami Addons on Windows.** The Windows package uses Kirigami Addons built from the official 1.16.2
source with six GPL-2.0-or-later QML files removed (RadioSelector, its button and Material style,
FormRadioSelectorDelegate and ConfigMobilePage, none of which KTasks uses), and the three LGPL files
that mention them adjusted. Those changes are the script `packaging/windows/install-kirigami-addons.sh`,
applied to the source at <https://download.kde.org/stable/kirigami-addons/>; the modified library
remains under the LGPL.

**Qt Multimedia.** Qt Multimedia plays the completion sound. On Linux it comes from your distribution
or the Flatpak runtime. The Windows package uses Qt's native Windows media backend
(`windowsmediaplugin.dll`) and does not include FFmpeg.

**Completion sound.** `data/sounds/task-complete.wav` is original to KTasks: it was synthesized for the
project (two sine tones, C6 and G6) and contains no third-party recordings.

**Akonadi.** Reading KOrganizer calendars through Akonadi is optional and is turned off in the official
packages; it is used only when you build KTasks yourself on a system with Akonadi.

KTasks is an independent project, not affiliated with or endorsed by KDE e.V. Nextcloud and Discord are
trademarks of their respective owners and are mentioned only to describe compatibility.
