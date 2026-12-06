# Simon Linux

An Arch-based live ISO with a graphical installer
([Calamares](https://calamares.io)), built with
[archiso](https://gitlab.archlinux.org/archlinux/archiso) from the `releng` profile.

- **12 desktops to choose from** in the installer: KDE Plasma (default), GNOME,
  Hyprland, XFCE, Cinnamon, COSMIC, MATE, Budgie, niri, LXQt, i3 and Sway
- **Software page** with extra picks, including AUR packages (ProtonUp-Qt, EnvyControl,
  ATLauncher) shipped on the ISO in a bundled local repo
- **Hardware detection** at install time: AMD/Intel/NVIDIA graphics drivers
  (`nvidia-open` for Turing and newer), `prime-run` on hybrid laptops, matching CPU
  microcode. Log: `/var/log/simon-hwdetect.log`
- **Gaming tweaks**: `ntsync` module, `vm.max_map_count = 2147483642`, swap on zram
- **Plasma setup** for new users: the "Nothing" theme, WhiteSur cursors, a custom
  panel layout and Windows-like touchpad gestures
  ([InputActions](https://inputactions.org))

## Building

Requirements: an up-to-date Arch Linux host with `archiso` and `base-devel`.

```sh
git clone https://github.com/sudo-bergmann/simon-linux.git ~/mydistro
cd ~/mydistro
./build.sh
```

`build.sh` (run as your normal user; it uses sudo where needed):

1. updates the host (`pacman -Syu`; skip with `--no-update`)
2. clones/updates the AUR packages into `aur/` (skip pulling with `--no-pull`) and builds
   them, plus Calamares from `pkgbuilds/calamares`, into `~/localrepo`. Packages are only
   rebuilt when they are missing, newer, forced (`--force`), or when a library they are
   built against changed (e.g. Python for Calamares, KWin for InputActions). A rebuild of
   the same version gets a bumped `pkgrel`.
3. regenerates the `localrepo` database and removes stale copies from the pacman cache
4. bundles the repo into the ISO and runs `mkarchiso`

The ISO ends up in `~/iso/`, the build log in `~/build.log`.
Use `./build.sh --no-iso` to only refresh the packages.

**Paths:** the profile expects to live in `~/mydistro` and uses `~/localrepo`, `~/iso`
and `~/archiso-work`. `pacman.conf` points `[localrepo]` at `file:///home/Simon/localrepo`;
change that line if your user name differs.

**Boot splash:** `syslinux/splash.png` (BIOS boot menu background) is not included in
this repository. Put your own 640×480 PNG there, otherwise the menu shows without a
background.

**Test vs. release builds:** `profiledef.sh` uses zstd level 3 for fast test builds.
The commented line below it switches to xz for a smaller release ISO.

## Layout

| Path | What |
|---|---|
| `profiledef.sh`, `packages.x86_64`, `pacman.conf` | archiso profile |
| `airootfs/etc/calamares/` | installer settings, modules, branding, slideshow |
| `airootfs/usr/local/bin/simon-hwdetect` | GPU/microcode detection (runs during install) |
| `airootfs/usr/local/bin/simon-installer` | starts Calamares from the live Plasma (Wayland) session |
| `airootfs/etc/skel/.config/` | default Plasma/app settings for new users |
| `pkgbuilds/calamares/` | Calamares PKGBUILD (system Python pinned, no debug package) |
| `build.sh`, `makepkg-local.conf` | build pipeline |
| `CHANGES.md` | detailed change log |

## Known limitations

- AUR packages (ProtonUp-Qt, EnvyControl, ATLauncher, InputActions) come from the ISO's
  bundled repo and do **not** receive updates on an installed system.
  `inputactions-kwin` must be rebuilt for every KWin release, so touchpad gestures stop
  working after the first Plasma update until it is rebuilt.
- Only the standard `linux` kernel is installed (no `linux-headers`, so no DKMS drivers).
- Booting the ISO with "copy to RAM" is not supported by the installer.

## Credits and licenses

- Based on the Arch Linux **archiso `releng` profile** (GPL-3.0-or-later).
- **Calamares** (GPL-3.0-or-later). PKGBUILD based on the AUR package `calamares`.
- **"Nothing" Plasma theme** by jomada (look-and-feel, Plasma theme and window decoration:
  GPL-3.0 / LGPL). **Wallpaper** `usr/share/wallpapers/SimonLinux` = "Nothing3" by
  jomada, **CC BY-SA 4.0**.
- **WhiteSur cursors** by vinceliuice (GPL-3.0).
- **Desktop screenshots** on the installer's Desktop page are from Wikimedia Commons
  under GPL, CC BY 4.0, CC BY-SA 3.0 and CC BY-SA 4.0. Authors and links are listed in
  [`airootfs/etc/calamares/images/desktops/CREDITS.txt`](airootfs/etc/calamares/images/desktops/CREDITS.txt).
- Packages built from the AUR keep their own licenses; their PKGBUILDs are fetched from
  the AUR by `build.sh` and are not part of this repository.

## License

Simon Linux is licensed under the **GNU General Public License v3.0 or later**,
see [`LICENSE`](LICENSE). This matches the archiso `releng` profile it is based on.
Third-party artwork and themes listed above keep their own licenses.
