# Singularity - install.sh: fixes for the hardware found, memory and sleep

# Each gated on the device it is for (`has`) or the profile's policy (`feature`).
tune_devices() {
  log "applying fixes for the hardware found"
  # Shorter deferred-probe timeout (the IPU6 sensor never resolves), and async
  # probing for intel_ish_ipc, whose variable firmware handshake otherwise
  # froze everything behind it, the touchpad included.
  if has ipu6-webcam; then
    edit_cmdline deferred_probe_timeout "deferred_probe_timeout=1"
  fi
  if has intel-ish; then
    edit_cmdline driver_async_probe "driver_async_probe=intel_ish_ipc"
  fi

  # --- boot speed ----------------------------------------------------------
  # vfat (for /boot) and the pointer helpers from the initramfs, so mounting
  # the ESP doesn't wait in the camera's module-loading stall.
  if has ipu6-webcam; then
    early_modules vfat mac_hid mousedev joydev
  fi

  # --- nvidia (desktop) ----------------------------------------------------
  # nvidia loaded from the initramfs, so it takes over before the greeter; the
  # kms hook is dropped, as it only added a 2s amdgpu wait.
  if feature early-nvidia && pacman -Q nvidia-open &>/dev/null; then
    early_modules nvidia nvidia_modeset nvidia_uvm nvidia_drm
    if grep -Eq '^HOOKS=\(.*\<kms\>' "$mkconf"; then
      note "leaving the integrated GPU out of the initramfs"
      [[ -f $mkconf.singularity.bak ]] || sudo cp "$mkconf" "$mkconf.singularity.bak"
      sudo sed -i -E '/^HOOKS=/ { s/ kms\>//; s/\(kms /(/ }' "$mkconf"
      rebuild_initramfs=1
    fi
  fi

  # --- SATA probing (desktop) ----------------------------------------------
  # Some boards' AHCI asks for staggered spin-up (~0.3s per empty port);
  # probing in parallel is fine for SSDs.
  if feature parallel-sata; then
    edit_cmdline libahci.ignore_sss "libahci.ignore_sss=1"
  fi

  # --- fans (desktop) ------------------------------------------------------
  # it87 for the board's fan headers needs ACPI's port claim ignored, or
  # CoolerControl sees only the GPU fans. Loaded at boot, not in the initramfs.
  fanconf=/etc/modprobe.d/singularity-it87.conf
  fanload=/etc/modules-load.d/singularity-it87.conf
  if has ite-superio && ! grep -qs 'ignore_resource_conflict=1' "$fanconf"; then
    note "setting up the motherboard fan driver"
    echo 'options it87 ignore_resource_conflict=1' | sudo tee "$fanconf" >/dev/null
    echo 'it87' | sudo tee "$fanload" >/dev/null
    sudo modprobe it87 || warn "it87 did not load -- is it87-dkms-git built? see dkms status"
  fi

  # --- panel self refresh --------------------------------------------------
  # PSR off: some laptop panels stay black after a resume. A modprobe.d
  # option, so cmdline rewrites can't drop it.
  psrconf=/etc/modprobe.d/singularity-i915.conf
  if has intel-panel && ! grep -qs 'enable_psr=0' "$psrconf"; then
    note "disabling i915 panel self refresh"
    echo 'options i915 enable_psr=0' | sudo tee "$psrconf" >/dev/null
    rebuild_initramfs=1
  fi

  # --- webcam (opt-in) ----------------------------------------------------
  # The IPU6 webcam stack blacklisted when picked: it can cost ~10s of stalled module loading at
  # boot, and a kernel oops at shutdown after hibernation.
  vscconf=/etc/modprobe.d/singularity-vsc.conf
  vscmods=(mei_vsc ivsc_csi ivsc_ace intel_ipu6 ov01a10)
  if step_on webcam-off && [[ "$(cat "$vscconf" 2>/dev/null)" != "$(printf 'blacklist %s\n' "${vscmods[@]}")" ]]; then
    log "switching the webcam off"
    printf 'blacklist %s\n' "${vscmods[@]}" | sudo tee "$vscconf" >/dev/null
    rebuild_initramfs=1
  fi
  return 0
}

# --- hibernation ---------------------------------------------------------
# A swapfile on / sized to RAM (zram can't hold an image; it keeps priority),
# the initramfs resume hook, and resume=/resume_offset= re-read every run.
# A failure only costs hibernation.
setup_hibernation() {
  local swapfile=/swapfile fstype ram_gib uuid offset
  fstype=$(findmnt -no FSTYPE -T /)
  ram_gib=$(awk '/^MemTotal:/ { print int($2 / 1048576) + 1 }' /proc/meminfo)
  if [[ ! -f $swapfile ]]; then
    log "creating a ${ram_gib}G swapfile for hibernation"
    # btrfs needs the file NOCOW and in one extent, which its own tool does
    if [[ $fstype == btrfs ]]; then
      sudo btrfs filesystem mkswapfile --size "${ram_gib}G" --uuid clear "$swapfile" >/dev/null
    else
      sudo mkswap -U clear --size "${ram_gib}G" --file "$swapfile" >/dev/null
    fi || { sudo rm -f "$swapfile"; return 1; }
  fi
  # into fstab only once it has been seen to work, or every boot fails a unit
  swapon --show=NAME --noheadings | grep -qx "$swapfile" || sudo swapon "$swapfile" || return 1
  if ! grep -Eq "^$swapfile[[:space:]]" /etc/fstab; then
    [[ -f /etc/fstab.singularity.bak ]] || sudo cp /etc/fstab /etc/fstab.singularity.bak
    printf '%s none swap defaults 0 0\n' "$swapfile" | sudo tee -a /etc/fstab >/dev/null
  fi

  # With the systemd hook, systemd-hibernate-resume does this job itself and
  # the busybox-only resume hook has nothing to add.
  if [[ -f $mkconf ]] && ! grep -Eq '^HOOKS=\(.*\<(resume|systemd)\>' "$mkconf"; then
    note "adding the resume hook to the initramfs"
    [[ -f $mkconf.singularity.bak ]] || sudo cp "$mkconf" "$mkconf.singularity.bak"
    # after filesystems and before fsck: the image has to be read back before
    # anything checks or mounts the disk it came from
    if grep -Eq '^HOOKS=\(.*\<fsck\>' "$mkconf"; then
      sudo sed -i -E '/^HOOKS=/ s/\<fsck\>/resume fsck/' "$mkconf"
    else
      sudo sed -i -E '/^HOOKS=/ s/\)/ resume)/' "$mkconf"
    fi
    rebuild_initramfs=1
  fi

  uuid=$(findmnt -no UUID -T "$swapfile")
  # filefrag's physical offset is wrong on btrfs, whose own tool gives the
  # one resume_offset wants
  if [[ $fstype == btrfs ]]; then
    offset=$(sudo btrfs inspect-internal map-swapfile -r "$swapfile" 2>/dev/null || true)
  else
    offset=$(sudo filefrag -v "$swapfile" 2>/dev/null | awk '$1 == "0:" { sub(/\.\.$/, "", $4); print $4; exit }' || true)
  fi
  [[ -n $uuid && -n $offset ]] || return 1
  edit_cmdline resume "resume=UUID=$uuid"
  edit_cmdline resume_offset "resume_offset=$offset"
}
hibernation() { step_on hibernation; }

# The reboot watchdog and compressed swap.
setup_memory() {
  # --- reboot watchdog -----------------------------------------------------
  # systemd arms the hardware watchdog for 10 minutes on every reboot, and it
  # keeps running through the firmware's POST; off here.
  put /etc/systemd/system.conf.d/singularity.conf
  sudo systemctl daemon-reload

  # --- zram ----------------------------------------------------------------
  # Compressed swap in RAM (zstd, half of RAM up to 4G), above any swapfile in
  # priority. zswap off, as it would compress pages on their way to zram.
  if step_on zram && [[ ! -f /etc/systemd/zram-generator.conf ]] && pacman -Q zram-generator &>/dev/null; then
    log "setting up zram swap"
    put /etc/systemd/zram-generator.conf
    sudo systemctl daemon-reload
    sudo systemctl start systemd-zram-setup@zram0.service || warn "zram did not start; it will from the next boot"
  fi
  if [[ -f /etc/systemd/zram-generator.conf ]]; then
    edit_cmdline zswap.enabled "zswap.enabled=0"
  fi
  return 0
}

# How the machine sleeps and what may wake it.
setup_sleep() {
  # Links behind Intel VMD stay at full power when the firmware denies ASPM,
  # which keeps s2idle out of S0ix; the hook turns ASPM L1 on around each sleep.
  put /usr/lib/systemd/system-sleep/singularity-vmd-aspm
  put /usr/lib/systemd/system-sleep/singularity-hibernate-window

  # Suspend lasts 55 min before hibernating (lid.sh suspends after 5 min and
  # wants 1 h in all; change both together).
  sleepconf=/etc/systemd/sleep.conf.d/singularity.conf
  if hibernation && ! grep -qsx 'HibernateDelaySec=55min' "$sleepconf"; then
    note "hibernating after 55 min of lid-closed suspend"
    sudo mkdir -p "${sleepconf%/*}"
    printf '[Sleep]\nHibernateDelaySec=55min\n' | sudo tee "$sleepconf" >/dev/null
  fi

  # The hibernation image capped at 4G, so the kernel drops cache before the
  # snapshot and resume (single-threaded LZO; Arch has no LZ4) stays quick.
  imageconf=/etc/tmpfiles.d/singularity-hibernate.conf
  image_size=4294967296
  if hibernation && ! grep -qs "image_size .* $image_size\$" "$imageconf"; then
    note "capping the hibernation image at $((image_size / 1024 ** 3))G"
    printf 'w /sys/power/image_size - - - - %s\n' "$image_size" \
      | sudo tee "$imageconf" >/dev/null
    sudo systemd-tmpfiles --create "$imageconf"
  fi

  # The touchpad can't wake the machine: its GPIO interrupt kept bouncing
  # s2idle back out. lid.sh's stay_dark() catches the strays.
  touchpadrule=/etc/udev/rules.d/90-singularity-touchpad-wake.rules
  if has i2c-touchpad && ! grep -qs 'i2c_hid_acpi' "$touchpadrule"; then
    note "disarming the touchpad as a wake source"
    sudo mkdir -p "${touchpadrule%/*}"
    printf '%s\n' \
      'ACTION=="add|change", SUBSYSTEM=="i2c", DRIVER=="i2c_hid_acpi", ATTR{power/wakeup}="disabled"' \
      | sudo tee "$touchpadrule" >/dev/null
    sudo udevadm control --reload
    sudo udevadm trigger --subsystem-match=i2c --action=change
  fi
  return 0
}
