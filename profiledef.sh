#!/usr/bin/env bash
# shellcheck disable=SC2034

iso_name="Simons-Linux"
iso_label="SIMONSLINUX_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="Simon <https://bergmann.page>"
iso_application="Simon Linux Live/Rescue DVD"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="arch"
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
# TEST builds: zstd level 3 (fast to build, a bit bigger ISO).
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '3' '-b' '1M')
# RELEASE builds: use the smallest ISO instead (slow), i.e. replace the line above with:
# airootfs_image_tool_options=('-comp' 'xz' '-Xbcj' 'x86,arm64' '-b' '1M' '-Xdict-size' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
kernel_params_aarch64="clk_ignore_unused pd_ignore_unused arm64.nopauth"
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/.automated_script.sh"]="0:0:755"
  ["/root/.gnupg"]="0:0:700"
  ["/usr/local/bin/choose-mirror"]="0:0:755"
  ["/usr/local/bin/Installation_guide"]="0:0:755"
  ["/usr/local/bin/simon-hwdetect"]="0:0:755"
  ["/usr/local/bin/livecd-sound"]="0:0:755"
  ["/usr/local/bin/simon-installer"]="0:0:755"
  ["/etc/gshadow"]="0:0:400"
  ["/etc/sudoers.d/live"]="0:0:440"
  ["/home/live"]="1000:1000:750"
  ["/home/live/Desktop"]="1000:1000:755"
  ["/home/live/Desktop/calamares.desktop"]="1000:1000:755"
  # Trailing "/" = applied recursively by mkarchiso (chown -R / chmod -R);
  # X = execute bit only on directories, so config files stay 644.
  ["/home/live/.config/"]="1000:1000:u=rwX,go=rX"
)
