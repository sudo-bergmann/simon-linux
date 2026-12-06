#!/usr/bin/env bash
# Simon Linux – full ISO build.
#
#   ./build.sh             update host, rebuild local packages if needed, build ISO
#   ./build.sh --force     rebuild ALL local packages (with a bumped pkgrel)
#   ./build.sh --no-update skip "pacman -Syu" on the host
#   ./build.sh --no-pull   don't "git pull" the AUR package folders
#   ./build.sh --no-iso    only update packages and the repo, don't build the ISO
#
# Run as your normal user (makepkg refuses root). sudo is used for pacman,
# the pacman cache and mkarchiso.
set -euo pipefail

PROFILE="$HOME/mydistro"
REPO="$HOME/localrepo"
REPO_NAME="localrepo"
WORK="$HOME/archiso-work"
OUT="$HOME/iso"
LOG="$HOME/build.log"
AUR_DIR="$PROFILE/aur"
MAKEPKG_CONF="$PROFILE/makepkg-local.conf"   # = /etc/makepkg.conf + no -debug packages
ISO_REPO_COPY="$PROFILE/airootfs/opt/simon-localrepo"   # repo bundled on the ISO for the installer
STAMP_DIR="$REPO/.stamps"

# Local packages, in build order (dependencies first).
#   name | folder | source (aur = git pull from AUR, local = never pull) | watch list
# "watch list": host packages the binary is built against. If one of their
# versions changes, the package is rebuilt with a bumped pkgrel
# (e.g. calamares links libpython3.x, KWin plugins must match the KWin version).
PACKAGES=(
  "calamares|$PROFILE/pkgbuilds/calamares|local|python kpmcore qt6-base qt6-declarative kcoreaddons yaml-cpp libpwquality"
  "python-inputs|$AUR_DIR/python-inputs|aur|python"
  "python-steam|$AUR_DIR/python-steam|aur|python"
  "protonup-qt|$AUR_DIR/protonup-qt|aur|python pyside6"
  "envycontrol|$AUR_DIR/envycontrol|aur|python"
  "atlauncher|$AUR_DIR/atlauncher|aur|"
  "inputactions-ctl|$AUR_DIR/inputactions-ctl|aur|qt6-base"
  # KWin plugin: built against the exact KWin version -> rebuilt whenever
  # KWin/Plasma/Qt updates. Split package: also builds inputactions-kwin-alpm-hook.
  "inputactions-kwin|$AUR_DIR/inputactions-kwin|aur|kwin qt6-base kcmutils kcoreaddons ki18n yaml-cpp libevdev"
)

FORCE=0 UPDATE=1 PULL=1 ISO=1
for a in "$@"; do
  case "$a" in
    --force) FORCE=1 ;; --no-update) UPDATE=0 ;; --no-pull) PULL=0 ;; --no-iso) ISO=0 ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "unknown option: $a" >&2; exit 1 ;;
  esac
done

[[ $EUID -ne 0 ]] || { echo "Run build.sh as your normal user, not root." >&2; exit 1; }

# Root cause of the libpython3.12 bug: ~/.local/bin contained a uv-managed
# python3.12 that CMake preferred. Build with a clean, system-only PATH.
CLEAN_PATH=/usr/local/sbin:/usr/local/bin:/usr/bin
mp() { env PATH="$CLEAN_PATH" makepkg --config "$MAKEPKG_CONF" "$@"; }

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

# --- 1. host update ---------------------------------------------------------
if (( UPDATE )); then
  log "Updating host (pacman -Syu)"
  sudo pacman -Syu
fi

# --- helpers ----------------------------------------------------------------
# Version of <name> currently in the repo folder (empty if none).
repo_version() {
  local f
  for f in "$REPO"/"$1"-*.pkg.tar.zst; do
    [[ -e $f ]] || continue
    read -r n v < <(pacman -Qp "$f" 2>/dev/null) || continue
    [[ $n == "$1" ]] && { echo "$v"; return; }
  done
}
# "pkgver-pkgrel" (with epoch) from a PKGBUILD file.
pkgbuild_version() {
  local dir=$1 file=${2:-PKGBUILD}
  (cd "$dir" && env PATH="$CLEAN_PATH" makepkg -p "$file" --printsrcinfo) |
    awk -F' = ' '$1=="\tepoch"{e=$2":"} $1=="\tpkgver"{v=$2} $1=="\tpkgrel"{r=$2} END{print e v "-" r}'
}
# Versions of the watched host packages (for "rebuild on ABI change").
watch_stamp() { [[ -n $1 ]] && pacman -Q $1 2>/dev/null | tr '\n' ' ' || true; }

mkdir -p "$REPO" "$STAMP_DIR"
changed=0

# --- 2. rebuild local packages ----------------------------------------------
for entry in "${PACKAGES[@]}"; do
  IFS='|' read -r name dir src watch <<<"$entry"
  log "Package $name"
  if [[ ! -d $dir && $src == aur ]]; then
    git clone -q "https://aur.archlinux.org/$name.git" "$dir"
    echo "  cloned from the AUR – review $dir/PKGBUILD before trusting it"
  fi
  [[ -f $dir/PKGBUILD ]] || { echo "  missing $dir/PKGBUILD – skipped" >&2; continue; }

  if [[ $src == aur ]] && (( PULL )); then
    git -C "$dir" checkout -q -- PKGBUILD 2>/dev/null || true
    git -C "$dir" pull -q --ff-only || echo "  git pull failed – building the current checkout"
  fi

  target=$(pkgbuild_version "$dir")
  current=$(repo_version "$name")
  stamp=$(watch_stamp "$watch")
  old_stamp=$(cat "$STAMP_DIR/$name" 2>/dev/null || true)

  reason=""
  if   [[ -z $current ]];                              then reason="not in repo"
  elif (( $(vercmp "$target" "$current") > 0 ));       then reason="new version $target (repo: $current)"
  elif (( FORCE ));                                    then reason="--force"
  elif [[ -n $watch && $stamp != "$old_stamp" ]];      then reason="dependencies changed: $stamp"
  fi
  if [[ -z $reason ]]; then echo "  up to date ($current)"; continue; fi
  echo "  rebuilding: $reason"

  # Same version already in the repo -> bump pkgrel (3 -> 3.1 -> 3.2 ...), so
  # pacman / mkarchiso never reuse a stale cached file with the same name.
  buildfile=PKGBUILD
  if [[ -n $current ]] && (( $(vercmp "$target" "$current") <= 0 )); then
    cur_rel=${current##*-}
    if [[ $cur_rel == *.* ]]; then new_rel="${cur_rel%%.*}.$(( ${cur_rel#*.} + 1 ))"; else new_rel="$cur_rel.1"; fi
    echo "  pkgrel $cur_rel -> $new_rel"
    buildfile=PKGBUILD.simon
    sed "s/^pkgrel=.*/pkgrel=$new_rel/" "$dir/PKGBUILD" > "$dir/$buildfile"
  fi

  # Make dependencies from the official repos (build deps may be installed).
  missing=$(cd "$dir" && env PATH="$CLEAN_PATH" makepkg -p "$buildfile" --printsrcinfo |
            awk -F' = ' '$1=="\tmakedepends"{print $2}' | xargs -r pacman -T || true)
  if [[ -n $missing ]]; then
    echo "  installing make dependencies: $missing"
    sudo pacman -S --needed --asdeps --noconfirm $missing
  fi

  # -d: runtime deps may only exist in our local repo (e.g. python-steam);
  # makedepends were checked above. --nocheck: test suites need extra AUR deps.
  ( cd "$dir" && mp -p "$buildfile" -fCd --nocheck --noconfirm )
  mapfile -t built < <(cd "$dir" && env PATH="$CLEAN_PATH" makepkg --config "$MAKEPKG_CONF" -p "$buildfile" --packagelist)
  [[ $buildfile != PKGBUILD ]] && rm -f "$dir/$buildfile"

  for f in "${built[@]}"; do
    [[ $f == *-debug-* ]] && { rm -f "$f"; continue; }
    [[ -f $f ]] || { echo "  expected $f was not built" >&2; exit 1; }
    read -r n _ < <(pacman -Qp "$f")          # split packages: replace each one's old file
    rm -f "$REPO/$n"-[0-9]*.pkg.tar.zst "$REPO/$n"-[0-9]*.pkg.tar.zst.sig
    cp "$f" "$REPO/"
  done
  rm -f "$dir"/*-debug-*.pkg.tar.zst
  echo "$stamp" > "$STAMP_DIR/$name"
  changed=1
done

# --- 3. repo database (always rebuilt from scratch) --------------------------
log "Regenerating $REPO_NAME database"
rm -f "$REPO"/*-debug-*.pkg.tar.zst
rm -f "$REPO/$REPO_NAME".db* "$REPO/$REPO_NAME".files*
repo-add -q "$REPO/$REPO_NAME.db.tar.gz" "$REPO"/*.pkg.tar.zst

# Remove cached copies of local packages so mkarchiso always installs the
# files from the repo (a same-named stale file in the cache would be reused).
log "Cleaning pacman cache entries of local packages"
for f in "$REPO"/*.pkg.tar.zst; do
  read -r n _ < <(pacman -Qp "$f")
  sudo find /var/cache/pacman/pkg -maxdepth 1 -name "$n-[0-9]*.pkg.tar.zst*" -print -delete
done

# Bundle the repo into the ISO so Calamares can install AUR picks (netinstall).
log "Copying $REPO_NAME into airootfs (/opt/simon-localrepo)"
rm -rf "$ISO_REPO_COPY"
mkdir -p "$ISO_REPO_COPY"
cp -a "$REPO"/*.pkg.tar.zst "$REPO/$REPO_NAME".db* "$REPO/$REPO_NAME".files* "$ISO_REPO_COPY"/

(( ISO )) || { log "Done (--no-iso)"; exit 0; }

# --- 4. build the ISO --------------------------------------------------------
log "Building ISO (log: $LOG)"
sudo rm -rf "$WORK"
sudo mkdir -p "$OUT"
set +e
sudo mkarchiso -v -w "$WORK" -o "$OUT" "$PROFILE" 2>&1 | tee "$LOG"
rc=${PIPESTATUS[0]}
set -e
if (( rc == 0 )); then
  log "ISO ready:"; ls -lh "$OUT"/*.iso
else
  echo "mkarchiso failed (exit $rc) – see $LOG" >&2; exit "$rc"
fi
