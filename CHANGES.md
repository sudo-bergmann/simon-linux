# Simon Linux – change log

## 2026-12-06

### Bug: `libpython3.12.so.1.0: cannot open shared object file`
**Diagnosis**
- Host: Python 3.14.10, only `/usr/lib/libpython3.14.so*` exists.
- `readelf -d` on `libcalamares.so.3.4.2` from `calamares-3.4.2-2` in ~/localrepo:
  `NEEDED libpython3.12.so.1.0`, so the *freshly built* package was already broken.
- Cause: `~/.local/bin/python3.12` (a uv-managed CPython 3.12 in
  `~/.local/share/uv/python/`) is in `$PATH`. CMake's FindPython chose it
  (`src/build/CMakeCache.txt`: `_Python_EXECUTABLE=/home/Simon/.local/bin/python3.12`)
  and linked against uv's libpython3.12. Rebuilding with `makepkg -sfC` hit the same
  interpreter every time.
- Stale cache: `/var/cache/pacman/pkg/calamares-3.4.2-2-x86_64.pkg.tar.zst` exists.
  It was identical to the broken repo file, but with an unchanged filename mkarchiso
  would also have reused an old cached copy. **Needs sudo to delete (see below).**

**Fix** (~/calamares-pkgbuild/PKGBUILD)
- `pkgrel=2` → `3`.
- `-DPython_EXECUTABLE=/usr/bin/python3 -DPython3_EXECUTABLE=/usr/bin/python3`.
- `python` added to `depends`.
- `options=('!debug')`: no more `calamares-debug-*` packages (the old one was deleted).
- Built with a clean `PATH=/usr/local/sbin:/usr/local/bin:/usr/bin`.
- Verified: `calamares-3.4.2-3` links `libpython3.14.so.1.0`. All modules used in
  settings.conf exist in `/usr/lib/calamares/modules` of the package
  (packagechooser/packagechooserq included).
- ~/localrepo: old 3.4.2-2 removed, db/files deleted and recreated with `repo-add`.

### Installer launcher (autostart + desktop icon)
- `pkexec` clears the environment, so Calamares running as root had no
  `WAYLAND_DISPLAY`/`XDG_RUNTIME_DIR` and could not open a window.
- New `airootfs/usr/local/bin/simon-installer`: waits up to 15 s for the Wayland
  socket, refuses a second instance, runs `sudo -n env HOME=/root WAYLAND_DISPLAY=…
  XDG_RUNTIME_DIR=… DISPLAY=… QT_QPA_PLATFORM="wayland;xcb" calamares -d`.
  Log: `/tmp/simon-installer.log`; Calamares log stays `/root/.cache/calamares/session.log`.
- Both `.desktop` files now `Exec=/usr/local/bin/simon-installer`.

### profiledef.sh
- `airootfs/etc/systemd/system/profiledef.sh` was a stray copy with file_permissions that
  were never applied (`/etc/gshadow` 400, `/etc/sudoers.d/live` 440, `/home/live` 750).
  Merged into the real profiledef.sh; the stray file moved to `_old/`.
- Added `/usr/local/bin/simon-installer` 0:0:755 and `/home/live` 1000:1000:750.
- squashfs: zstd level 3 for test builds; the xz release line is kept as a comment.

### Calamares configuration
- settings.conf: `netinstall` added to the show sequence (after packagechooser@desktop).
- `modules/packages.conf#` → `packages.conf`. With the `#` in the name Calamares never
  loaded it, so the packages module had no backend.
- `modules/unpackfs.conf` was the upstream *example* (copied `../CHANGES` and
  `src/qml/...`). Replaced with the real config: `airootfs.sfs` (squashfs) → `/`,
  `vmlinuz-linux` → `/boot/vmlinuz-linux`. Paths checked against the ISO mkarchiso built:
  `arch/x86_64/airootfs.sfs`, `arch/boot/x86_64/vmlinuz-linux`.
- `modules/initcpiocfg.conf`: removed the example hooks `bogus` (prepend/append/remove).
  They would have put a non-existent hook into mkinitcpio.conf.
- `modules/shellprocess.conf` (example with `slowloris` etc., not used): now a no-op.
- `modules/plasmalnf.conf`: tab character broke YAML parsing.
- `modules/partition.conf`: `userSwapChoices: [none]`, because swap is zram now.
- `modules/shellprocess_keyring.conf`: also adds a temporary `[localrepo]`
  (`file:///opt/simon-localrepo`) to the target's pacman.conf, so AUR packages from
  netinstall can be installed.
- `modules/shellprocess_cleanup.conf` rewritten. In addition to before, it now removes:
  livecd-alsa-unmuter, livecd-sound files, Installation_guide, choose-mirror script,
  systemd-time-wait-sync, cloud-init wants, gpt-auto-generator mask, resolved archiso
  conf, motd, the simon-installer wrapper, the temporary localrepo section and
  /opt/simon-localrepo. Removes `calamares`, `mkinitcpio-archiso` and `livecd-sounds`
  with one pacman command each (before, a single failure skipped all three).
  linux.preset is still restored before `initcpio`.
- branding.desc: product name and `bootloaderEntryName` changed from the example
  "FancyGL / Venomous Vole" to "Simon Linux". (This is the installed system's GRUB
  distributor name; the ISO boot menu is unchanged.) Images unchanged.
- Leftover backups (`settings.conf.save*`, `packages.conf.save`, `locale.conf.save`)
  moved from airootfs to `_old/calamares/`.
- All YAML (settings.conf, modules/*.conf, netinstall.yaml, branding.desc) parses.

### Network
- Removed `dbus-org.freedesktop.network1.service` → systemd-networkd alias (could
  D-Bus-activate networkd next to NetworkManager).
- networkd `.network` files and `networkd.conf.d` moved to `_old/networkd/`.
- NetworkManager.service symlink present; iwd/systemd-networkd not enabled.

### Packages
- All names in packages.x86_64, packagechooser_desktop.conf and netinstall.yaml exist
  (`pacman -Sp`), except `calamares`, which comes from localrepo.
- `peazip` is in [extra], so no AUR build (it was already in Simon's Picks).
- New AUR packages in ~/localrepo (PKGBUILDs in `aur/`, reviewed): protonup-qt,
  envycontrol, atlauncher*, plus protonup-qt's AUR deps python-inputs and python-steam.
  Added to "Simon's Picks". *atlauncher needs `jdk17-openjdk` on the host to build.
- `makepkg-local.conf`: /etc/makepkg.conf + `OPTIONS+=(!debug)`.

### Gaming tweaks
- `/etc/sysctl.d/99-gaming.conf`: `vm.max_map_count = 2147483642`.
- `/etc/modules-load.d/ntsync.conf` (linux 7.3.7 ships `drivers/misc/ntsync.ko.zst`).
- zram: `zram-generator` in packages.x86_64, `/etc/systemd/zram-generator.conf`
  (min(RAM/2, 8 GiB), zstd), `/etc/sysctl.d/99-zram.conf` (swappiness 180 etc.).

### simon-hwdetect
- NVIDIA: nvidia-open is chosen only for Turing and newer (chip codename TU/GA/GH/AD/GB
  from lspci). Before, only GTX 9xx/10xx were excluded, so Kepler/Maxwell GT/GTX 6xx/7xx
  got nvidia-open, which does not support them.

### build.sh (new)
- `pacman -Syu` → rebuild local packages → db from scratch → delete cached copies in
  /var/cache/pacman/pkg → copy repo to airootfs/opt/simon-localrepo → clean work dir
  → mkarchiso with `tee ~/build.log`.
- A package is rebuilt when it is missing, its PKGBUILD is newer, `--force` is given, or
  a watched host package changed (calamares: python, kpmcore, qt6, …). Same version →
  pkgrel bumped automatically (3 → 3.1 → 3.2) via a temporary PKGBUILD.simon.
- Builds with a clean PATH (avoids the uv Python). No -debug packages in the repo.

### git
- `git init` with .gitignore: syslinux/splash.png, ISOs, packages, logs, work dirs,
  aur/, airootfs/opt/simon-localrepo/, _old/.

### Gestures: InputActions (requested as "kwin-winlike-gestures", which does not exist)
- No package with that name exists in the official repos or the AUR. Replaced, as you
  decided, with the AUR package `inputactions-kwin` 0.9.2.1 (KWin plugin `kwin_gestures`)
  plus its dependency `inputactions-ctl`. PKGBUILDs in `aur/`, reviewed.
- Added to the "plasma" item in packagechooser_desktop.conf and to packages.x86_64.
- Enabling: the plugin has `EnabledByDefault: false`, so `[Plugins] kwin_gesturesEnabled=true`
  is set in the skel/live `kwinrc`.
- Config: `~/.config/inputactions/config.yaml` via /etc/skel (not /etc/inputactions, which
  would override every user's own file). Windows-style gestures: 3 up = Overview,
  3 down = Show Desktop, 3 left/right = Alt+Tab, 4 left/right = switch desktop.
- Conflicts: the plugin's input filter runs *before* KWin's gesture handler
  (src/input/KWinInputBackend.h). Configured gestures block KWin's (block_events
  defaults to true); unconfigured ones still reach KWin. inputactions-kwin `provides`
  `inputactions`, so it cannot be installed together with other InputActions builds.
  Not added: the optional udev rule (`TAG+="uaccess"` on touchpads), which gives every
  program access to the touchpad. Only tap gestures need it.
- build.sh rebuilds it whenever kwin/qt6-base/kcmutils/kcoreaddons/ki18n/yaml-cpp/libevdev
  change. Split packages are handled; `inputactions-kwin-alpm-hook` lands in the repo too.

### Plasma setup in /etc/skel and /home/live
- Themes copied to airootfs/usr/share (none are in the official repos):
  look-and-feel/desktoptheme/aurorae "Nothing" (GPL-3/LGPL), color-schemes/Nothing.colors,
  icons/WhiteSur-cursors, wallpapers/SimonLinux (= Nothing3, CC-BY-SA-4.0). Icons:
  breeze-dark (already in plasma-meta).
- Configs (to etc/skel/.config and home/live/.config): kdeglobals, kdedefaults/*,
  plasmarc, plasma-org.kde.plasma.desktop-appletsrc, plasmashellrc, kglobalshortcutsrc,
  kwinrc, krunnerrc, kscreenlockerrc, kactivitymanagerdrc (the containments reference
  its activity ID), kxkbrc, mimeapps.list, dolphinrc, katevirc, arkrc, spectaclerc,
  kitty/{kitty.conf,current-theme.conf}, fastfetch/config.jsonc, inputactions/config.yaml.
- Removed: kdeglobals/dolphinrc `[KFileDialog Settings]` (recent paths), kwinrc
  `[Tiling]*` (per-monitor), plasmarc `usersWallpapers`, arkrc `DirHistory`, spectaclerc
  last-save locations. Wallpaper path → /usr/share/wallpapers/SimonLinux/. A script
  check confirmed no /home or personal strings are left.
- Not copied: kwalletrc, kwinoutputconfig.json, bluedevil/powerdevil, kdeconnect, baloo,
  user-dirs, recently-used, kcminputrc (contained only a G502-specific section).
- profiledef.sh: `["/home/live/.config/"]="1000:1000:u=rwX,go=rX"`. The trailing `/`
  makes mkarchiso apply it recursively; without it the copied configs would be root-owned.

### First build with build.sh (18:01)
- ISO built OK. Verified in the work dir: calamares 3.4.2-3 → libpython3.14, inputactions-kwin
  present, /opt/simon-localrepo present, /home/live/.config owned 1000:1000.
- Build log error `binary not found: 'nbd-client'` (archiso_pxe_nbd hook): the releng package
  `nbd` was missing from packages.x86_64. Added. Only affects PXE/NBD network boot.
- Harmless: fontconfig `.INSTALL: vercmp: command not found` during pacstrap; missing
  firmware warnings for rare server NICs/SCSI controllers.

### VM test 1 fixes (install failed: "pacman -Sy returned error code 1")
- Cause: no DNS inside the target chroot. mount.conf mounts an empty tmpfs on /run, and
  the target's /etc/resolv.conf links to /run/systemd/resolve/stub-resolv.conf. IPs worked
  (ping 1.1.1.1), mirror hostnames didn't. Fix: mount.conf bind-mounts
  /run/systemd/resolve into the target (the mount module creates the mount point).
- KDE Welcome Center popup: `plasma-welcomerc` (LastSeenVersion=99.0.0, ShowUpdatePage=false)
  in /etc/skel/.config and /home/live/.config. Still available from the menu.
- Welcome image: languages.png (320x149 upscaled) replaced by branding/default/welcome.png
  (1200x520, rendered from welcome.svg, monochrome Nothing style).
- Desktop page: screenshot for every packagechooser item, in
  /etc/calamares/images/desktops/*.jpg (800x450). Sources and licenses in CREDITS.txt there
  (Wikimedia Commons; niri: drawn card with the niri logo, no suitable screenshot exists).
- Slideshow (show.qml): the upstream example ("This is a second Slide element") replaced with
  7 Simon Linux slides, 9 s each (was 1 s), fade-in, loops; qmllint clean.

### Preparing the public GitHub repo
- Calamares PKGBUILD copied into `pkgbuilds/calamares/` (with a regenerated .SRCINFO);
  build.sh now builds from there. `~/calamares-pkgbuild` is no longer used by the build.
- README.md: features, how to build, layout, known limitations, credits/licenses.
- LICENSE: GPL-3.0-or-later (same as the archiso releng profile); README License section.

### Bare-metal test fix: "Bad unpackfs configuration"
- Cause: on machines with enough RAM (16 GB laptop), archiso copied the live image to RAM
  automatically and unmounted /run/archiso/bootmnt, so unpackfs couldn't find
  arch/x86_64/airootfs.sfs or the kernel. The 6 GB VM didn't trigger this.
- Fix: `copytoram=n` added to every local boot entry (efiboot/loader/entries 01 + 02,
  syslinux/archiso_sys-linux.cfg, grub/grub.cfg, grub/loopback.cfg). PXE entries unchanged.
  The USB stick must stay plugged in during installation.
- Workaround for already-built ISOs: in the live system run
  `sudo mkdir -p /run/archiso/bootmnt && sudo mount -o ro /dev/disk/by-label/<ISO label> /run/archiso/bootmnt`
  before starting the installer, or press `e` in the boot menu and append `copytoram=n`.
