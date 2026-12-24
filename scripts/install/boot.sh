# Singularity - install.sh: kernel command line, boot menu, kernels, initramfs

# --- kernel command line -------------------------------------------------
# Per boot loader: a UKI's /etc/kernel/cmdline, systemd-boot's options lines,
# or GRUB_CMDLINE_LINUX_DEFAULT. Changes go through edit_cmdline, files are
# backed up first, and the image or grub.cfg is rebuilt once at the end.
boot_detect() {
  cmdline_mode="" cmdline_files=()
  if [[ -f /etc/kernel/cmdline ]]; then
    cmdline_mode=plain cmdline_files=(/etc/kernel/cmdline)
  elif compgen -G "/boot/loader/entries/*.conf" >/dev/null; then
    cmdline_mode=options
    mapfile -t cmdline_files < <(grep -l '^options' /boot/loader/entries/*.conf || true)
  elif [[ -f /etc/default/grub ]] && command -v grub-mkconfig &>/dev/null; then
    cmdline_mode=grub cmdline_files=(/etc/default/grub)
  else
    warn "no systemd-boot entry, /etc/kernel/cmdline or GRUB config found, leaving the kernel command line alone"
  fi
  mkconf=/etc/mkinitcpio.conf
  esp=$(sudo bootctl -p 2>/dev/null || true)
  cmdline_changed=0
  rebuild_initramfs=0
  if $setup_only; then rebuild_initramfs=1; fi
  return 0
}

# Puts $1 over $2 only when the options differ as a set of words, and never
# an empty one or one without root= (GRUB's has none: grub-mkconfig adds it).
words() { sed -E 's/^GRUB_CMDLINE_LINUX_DEFAULT="(.*)"$/\1/' "$1" | tr -s ' \t' '\n\n' | sort; }
install_cmdline() {
  local tmp=$1 f=$2
  if [[ $(words "$tmp") == "$(words "$f")" ]]; then
    rm -f "$tmp"
    return 1
  fi
  if [[ -s $tmp ]] && { [[ $cmdline_mode == grub ]] || grep -q 'root=' "$tmp"; }; then
    [[ -f $f.singularity.bak ]] || sudo cp "$f" "$f.singularity.bak"
    sudo cp "$tmp" "$f"
    rm -f "$tmp"
    return 0
  fi
  warn "refusing to write $f, the result had no root= in it"
  rm -f "$tmp"
  return 1
}

# edit_cmdline KEY TOKENS -- drop every KEY= token (with an empty KEY every
# verbosity knob) and append TOKENS. Token by token, since a global s///
# loses every other adjacent option.
edit_cmdline() {
  local key=$1 add=$2 f tmp
  for f in "${cmdline_files[@]}"; do
    tmp=$(mktemp)
    awk -v mode="$cmdline_mode" -v key="$key" -v add="$add" '
      function edit(s,   i, n, a, out) {
        n = split(s, a, /[ \t]+/)
        out = ""
        for (i = 1; i <= n; i++) {
          if (a[i] == "") continue
          if (key != "" && index(a[i], key "=") == 1) continue
          if (key == "" && a[i] ~ /^(quiet|splash|loglevel=[0-9]|rd\.udev\.log_level=[0-9]|(rd\.)?systemd\.show_status=.*)$/) continue
          out = out (out == "" ? "" : " ") a[i]
        }
        return out (out == "" ? "" : " ") add
      }
      mode == "options" && /^[[:space:]]*options[[:space:]]/ {
        sub(/^[[:space:]]*options[[:space:]]+/, "")
        print "options " edit($0)
        next
      }
      mode == "plain" && NF { print edit($0); next }
      mode == "grub" && /^GRUB_CMDLINE_LINUX_DEFAULT=/ {
        sub(/^GRUB_CMDLINE_LINUX_DEFAULT=/, "")
        gsub(/^["\047]|["\047]$/, "")
        print "GRUB_CMDLINE_LINUX_DEFAULT=\"" edit($0) "\""
        next
      }
      { print }
    ' "$f" > "$tmp"
    install_cmdline "$tmp" "$f" && cmdline_changed=1
  done
  return 0
}

# early_modules MODULE... -- adds whichever aren't there yet to MODULES=().
early_modules() {
  local m missing=()
  [[ -f $mkconf ]] || return 0
  for m in "$@"; do
    grep -Eq "^MODULES=\(.*\<$m\>" "$mkconf" || missing+=("$m")
  done
  (( ${#missing[@]} )) || return 0
  note "loading ${missing[*]} from the initramfs"
  [[ -f $mkconf.singularity.bak ]] || sudo cp "$mkconf" "$mkconf.singularity.bak"
  if grep -q '^MODULES=(' "$mkconf"; then
    sudo sed -i -E "s/^MODULES=\(([^)]*)\)/MODULES=(\1 ${missing[*]})/; s/^MODULES=\( /MODULES=(/" "$mkconf"
  else
    echo "MODULES=(${missing[*]})" | sudo tee -a "$mkconf" >/dev/null
  fi
  rebuild_initramfs=1
}

# drop_unused_image PRESET -- removes the separate initramfs PRESET no longer
# builds, now that it's inside the UKI: on a small ESP the two don't both fit.
# One that a boot entry still loads stays.
drop_unused_image() {
  local img
  img=$(sed -n 's/^#default_image="\(.*\)"$/\1/p' "$1")
  [[ -n $img ]] && sudo test -f "$img" || return 0
  sudo grep -rqsF "${img##*/}" "$esp/loader/entries" && return 0
  log "removing $img, which the unified kernel image replaces"
  sudo rm -f "$img"
}

# Verbosity, the boot menu and every kernel's boot entry.
setup_boot() {
  # --- boot verbosity ------------------------------------------------------
  # Quiet by default; BOOT_VERBOSE=1 ./install.sh brings systemd's [ OK ] lines
  # back for debugging a hang.
  BOOT_VERBOSE=${BOOT_VERBOSE:-0}
  if ! step_on quiet-boot && (( ! BOOT_VERBOSE )); then
    : # left as it is
  elif (( BOOT_VERBOSE )); then
    log "making the boot verbose"
    edit_cmdline "" "systemd.show_status=1"
  else
    log "making the boot quiet"
    edit_cmdline "" "quiet loglevel=3 rd.udev.log_level=3 systemd.show_status=false"
  fi

  # --- boot splash and menu ------------------------------------------------
  # the UKI's Arch logo (--splash) stays up over the firmware's
  for preset in /etc/mkinitcpio.d/*.preset; do
    grep -Eqs '^[^#]*--splash' "$preset" || continue
    note "removing the Arch splash from ${preset##*/}"
    [[ -f $preset.singularity.bak ]] || sudo cp "$preset" "$preset.singularity.bak"
    sudo sed -i -E '/^[^#]/ s/ ?--splash[= ][^ "'\'']*//' "$preset"
    rebuild_initramfs=1
  done

  # systemd-boot's menu hidden (hold Space to show it); an EFI-variable timeout
  # would beat loader.conf, so it's cleared
  loaderconf=$esp/loader/loader.conf
  if step_on boot-menu && [[ -n $esp ]] && sudo test -f "$loaderconf" && ! sudo grep -Eqx 'timeout[[:space:]]+0' "$loaderconf"; then
    log "hiding the boot menu"
    sudo test -f "$loaderconf.singularity.bak" || sudo cp "$loaderconf" "$loaderconf.singularity.bak"
    sudo sed -i -E '/^[[:space:]]*timeout([[:space:]]|$)/d' "$loaderconf"
    echo 'timeout 0' | sudo tee -a "$loaderconf" >/dev/null
  fi
  if step_on boot-menu && [[ -e /sys/firmware/efi/efivars/LoaderConfigTimeout-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f ]]; then
    sudo bootctl set-timeout "" || true
  fi

  # Other kernels boot the way linux does: each preset builds a UKI next to
  # linux's, or (ESP at /boot) a systemd-boot entry copies linux's. The first
  # time linux-cachyos is installed it becomes the default entry; Settings >
  # Login & Startup switches kernels after that. The stock linux stays as a
  # fallback.
  for kernel in linux-cachyos linux-zen linux-lts; do
    preset=/etc/mkinitcpio.d/$kernel.preset
    [[ -f $preset && -n $esp ]] || continue
    entry=""
    linux_uki=$(sed -n 's/^default_uki="\(.*\)"$/\1/p' /etc/mkinitcpio.d/linux.preset 2>/dev/null || true)
    linux_conf=$(sudo grep -lE '^linux[[:space:]]+/vmlinuz-linux$' "$esp"/loader/entries/*.conf 2>/dev/null | head -n1 || true)
    if [[ -n $linux_uki ]]; then
      uki=$(sed -n 's/^default_uki="\(.*\)"$/\1/p' "$preset")
      if [[ -z $uki ]]; then
        uki=${linux_uki%/*}/arch-$kernel.efi
        log "building $kernel as a unified kernel image"
        sudo cp "$preset" "$preset.singularity.bak"
        sudo sed -i -E -e "s|^#?default_uki=.*|default_uki=\"$uki\"|" -e 's|^default_image=|#&|' "$preset"
        rebuild_initramfs=1
      fi
      drop_unused_image "$preset"
      # an earlier build that failed, say on a full ESP
      sudo test -s "$uki" || rebuild_initramfs=1
      entry=${uki##*/}
    elif [[ $esp == /boot && -n $linux_conf ]]; then
      conf=${linux_conf%/*}/$kernel.conf
      if ! sudo test -f "$conf"; then
        case $kernel in linux-cachyos) title=CachyOS ;; linux-zen) title=Zen ;; linux-lts) title=LTS ;; esac
        log "adding a boot entry for $kernel"
        sudo sed -E -e "s|^title.*|title   Arch Linux ($title)|" -e "s|/vmlinuz-linux\$|/vmlinuz-$kernel|" \
          -e "s|/initramfs-linux\\.img\$|/initramfs-$kernel.img|" "$linux_conf" | sudo tee "$conf" >/dev/null
      fi
      entry=${conf##*/}
    else
      warn "$kernel is installed, but no UKI or systemd-boot entry for linux to copy; add a boot entry for it"
    fi
    if [[ $kernel == linux-cachyos ]] && (( new_kernel )) && [[ -n $entry ]] && step_on cachyos-default; then
      log "making linux-cachyos the default boot entry"
      sudo bootctl set-default "$entry" || warn "could not make $entry the default"
    fi
  done
  return 0
}

# Dual boot: Windows moves its Boot Manager back to the front of the
# firmware boot order; linux-bootmgr-first puts systemd-boot first again at
# every boot.
setup_dual_boot() {
  if [[ -n $esp && -d /sys/firmware/efi ]]; then
    $setup_only || sudo pacman -S --needed --noconfirm efibootmgr >/dev/null
    if step_on dual-boot && efibootmgr 2>/dev/null | grep -q 'Windows Boot Manager'; then
      log "keeping systemd-boot first in the firmware boot order"
      put /usr/local/lib/singularity/linux-bootmgr-first
      put /etc/systemd/system/linux-bootmgr-first.service
      sudo systemctl daemon-reload
      quiet sudo systemctl enable linux-bootmgr-first.service
    fi
    # windows-esp-sync's copy of Windows Boot Manager on systemd-boot's ESP made
    # AMI firmware treat that disk as Windows' and delete the Linux entry; remove
    # the service, the copy and the firmware entry it grew. Windows on its own
    # disk boots from its own firmware entry (singularity-boot next-windows).
    if [[ -e /etc/systemd/system/windows-esp-sync.service ]]; then
      log "removing the Windows Boot Manager copy from systemd-boot's ESP"
      sudo systemctl disable windows-esp-sync.service 2>/dev/null || true
      sudo rm -f /etc/systemd/system/windows-esp-sync.service /usr/local/lib/singularity/windows-esp-sync
      sudo systemctl daemon-reload
    fi
    if sudo test -f "$esp/EFI/Microsoft/.singularity-sync"; then
      sudo rm -rf "$esp/EFI/Microsoft"
      partuuid=$(lsblk -no PARTUUID "$(findmnt -no SOURCE -T "$esp")")
      for num in $(efibootmgr | grep -iF "GPT,$partuuid," | grep -iF 'EFI\Microsoft\Boot\bootmgfw.efi' |
                   sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\).*/\1/p'); do
        sudo efibootmgr -q -b "$num" -B
      done
      # puts the Linux Boot Manager entry back if the firmware already dropped it
      sudo bootctl install
    fi
  fi
  return 0
}

# Everything that changed what the boot reads, applied once.
apply_boot() {
  if (( cmdline_changed )); then
    case $cmdline_mode in
      plain) rebuild_initramfs=1 ;;
      grub)  log "regenerating grub.cfg"; quiet sudo grub-mkconfig -o /boot/grub/grub.cfg ;;
    esac
  fi
  if (( rebuild_initramfs )); then
    log "rebuilding the initramfs"
    quiet sudo mkinitcpio -P || {
      df -h "${esp:-/boot}" >&2 || true
      die "a boot image didn't build (see the output above; often a full boot partition). Fix that and rerun before rebooting"
    }
  fi
  return 0
}
