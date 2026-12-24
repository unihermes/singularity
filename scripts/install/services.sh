# Singularity - install.sh: system and user services

# Network: iwd (Wi-Fi), systemd-networkd (addresses, DHCP config only when
# none exists), systemd-resolved (DNS). Both links count towards online, so
# timesyncd works on either. Left as it is when the choices turn it off.
setup_network() {
  log "setting up the network (iwd and systemd-networkd)"
  if ! compgen -G "/etc/systemd/network/*.network" >/dev/null; then
    note "adding DHCP configs for systemd-networkd"
    if has wifi; then put /etc/systemd/network/25-wireless.network; fi
    put /etc/systemd/network/20-wired.network
  elif [[ $(cat /etc/systemd/network/20-wired.network 2>/dev/null) == $'[Match]\nType=ether\n\n[Link]\nRequiredForOnline=no\n\n[Network]\nDHCP=yes' ]]; then
    # The config an earlier install.sh wrote, unedited: bring it up to date.
    note "letting the wired link count towards being online"
    put /etc/systemd/network/20-wired.network
    systemctl is-active -q systemd-networkd && sudo networkctl reload
  fi
  # --any: one link online is enough, so an unplugged port or idle Wi-Fi never
  # makes boot sit out wait-online's full timeout.
  put /etc/systemd/system/systemd-networkd-wait-online.service.d/singularity.conf
  sudo systemctl daemon-reload

  # NetworkManager and wpa_supplicant disabled (not stopped, so this run keeps
  # its connection): they'd fight networkd and iwd.
  for unit in NetworkManager.service NetworkManager-wait-online.service wpa_supplicant.service; do
    if systemctl is-enabled -q "$unit" 2>/dev/null; then
      log "disabling $unit (iwd and systemd-networkd manage the network)"
      quiet sudo systemctl disable "$unit"
      if [[ $unit == NetworkManager.service ]]; then
        warn "NetworkManager is off from the next boot: join Wi-Fi again from the bar"
      fi
    fi
  done
  # LLMNR is a Windows-era name lookup that resolved answers on every interface
  # (port 5355). Nothing here uses it; mDNS (.local names) stays on.
  put /etc/systemd/resolved.conf.d/singularity.conf
  quiet sudo systemctl enable --now systemd-networkd systemd-resolved
  if has wifi; then
    quiet sudo systemctl enable --now iwd
  fi
  sudo systemctl try-reload-or-restart systemd-resolved
  # resolv.conf onto resolved's stub, once it's running (a symlink is left)
  if [[ ! -L /etc/resolv.conf ]]; then
    [[ -f /etc/resolv.conf ]] && sudo cp /etc/resolv.conf /etc/resolv.conf.singularity.bak
    sudo ln -sf ../run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
  fi
  return 0
}

# What runs in the background, for the hardware and packages that are there.
enable_services() {
  log "enabling services"
  # seatd: through logind, Hyprland could ask for the touchpad before logind
  # had it, and never retried.
  put /etc/systemd/system/seatd.service.d/singularity.conf
  sudo systemctl daemon-reload
  quiet sudo systemctl enable --now seatd.service
  sudo usermod -aG seat "$USER"

  # The user units linked from dotfiles/systemd are new to the user manager.
  systemctl --user daemon-reload || true
  quiet systemctl --user enable --now pipewire pipewire-pulse wireplumber ||
    warn "could not enable the pipewire user units"

  # Weekly paccache (pacman-contrib) keeps the last three versions of each
  # package, enough to downgrade from, so the cache stops growing forever.
  if step_on paccache; then quiet sudo systemctl enable --now paccache.timer; fi
  # Weekly TRIM of mounted SSDs (util-linux's timer, off by default)
  if step_on fstrim; then quiet sudo systemctl enable --now fstrim.timer; fi

  # Docker and libvirt sockets for the opt-in extras, the user in their
  # groups; Syncthing as a user service.
  if pacman -Q docker &>/dev/null; then
    log "enabling Docker, and adding you to its group (as good as root)"
    quiet sudo systemctl enable --now docker.socket
    sudo usermod -aG docker "$USER"
  fi
  if pacman -Q libvirt &>/dev/null; then
    log "enabling libvirt, and adding you to its group"
    quiet sudo systemctl enable --now libvirtd.socket
    sudo usermod -aG libvirt "$USER"
  fi
  if pacman -Q syncthing &>/dev/null; then
    quiet systemctl --user enable --now syncthing.service || warn "could not enable syncthing"
  fi

  # gamemoderun only reaches its CPU governor and priority tweaks for members
  if feature gaming && getent group gamemode >/dev/null; then
    sudo usermod -aG gamemode "$USER"
  fi

  # Nothing enables BlueZ on a Minimal install, and the bar's Bluetooth module
  # and the pairing agent below both need its daemon.
  if has bluetooth; then
    quiet sudo systemctl enable --now bluetooth.service
  fi
  # power-profiles-daemon drives platform_profile and EPP together (some laptops
  # boot into "quiet"); not TLP, which the bar can't switch
  if have_unit power-profiles-daemon.service; then
    note "enabling power-profiles-daemon"
    quiet sudo systemctl enable --now power-profiles-daemon.service
    # Desktop: Power Saver boosts the CPU while a game runs (PPD caps it at base clock)
    if [[ $machine == desktop ]]; then
      put /usr/local/lib/singularity/singularity-cpu-boost
      put /etc/systemd/system/singularity-cpu-boost.service
      sudo systemctl daemon-reload
      quiet sudo systemctl enable --now singularity-cpu-boost.service
    fi
  fi

  # Ollama for the sidebar's local engine, with a 32768-token context (its
  # default is too small for coding tools).
  if have_unit ollama.service; then
    note "enabling ollama"
    put /etc/systemd/system/ollama.service.d/context.conf
    sudo systemctl daemon-reload
    quiet sudo systemctl enable --now ollama.service
    # One small model so the Ollama tab has something to run, only when none is
    # there yet; OLLAMA_MODEL=name picks another, OLLAMA_MODEL=none skips it.
    ollama_model=${OLLAMA_MODEL:-qwen3.5:4b}
    if [[ $ollama_model != none ]] && ! $setup_only && step_on ollama-model && command -v ollama &>/dev/null; then
      for _ in {1..20}; do ollama list &>/dev/null && break; sleep 0.5; done
      if [[ $(ollama list 2>/dev/null | tail -n +2) == "" ]]; then
        log "downloading the $ollama_model model for the Ollama tab"
        ollama pull "$ollama_model" || warn "could not download $ollama_model: run ollama pull $ollama_model later"
      fi
    fi
  fi

  # CoolerControl's daemon applies the fan curves, with or without its window
  # open.
  if feature cooling && have_unit coolercontrold.service; then
    note "enabling coolercontrold"
    quiet sudo systemctl enable --now coolercontrold.service
  elif ! feature cooling && systemctl is-enabled -q coolercontrold.service 2>/dev/null; then
    note "disabling desktop cooling for the laptop profile"
    quiet sudo systemctl disable --now coolercontrold.service
  fi

  # the BlueZ pairing agent, a user service (see its unit)
  if has bluetooth && command -v bt-agent &>/dev/null; then
    note "enabling the bluetooth pairing agent"
    quiet systemctl --user enable --now bt-agent.service ||
      warn "could not enable the bluetooth pairing agent"
  fi

  # restores the Bluetooth adapter's power state (see the unit)
  if has bluetooth; then
    note "enabling Bluetooth power state restore"
    quiet systemctl --user enable --now bt-power-restore.service ||
      warn "could not enable Bluetooth power state restore"
  fi

  # iwd as Type=exec, so the greeter doesn't wait out its module stall
  if has wifi && have_unit iwd.service; then
    note "stopping ly from waiting on iwd"
    put /etc/systemd/system/iwd.service.d/singularity.conf
    sudo systemctl daemon-reload
  fi

  # TPM SRK setup masked (~2s a boot, unused), with the pcr units that need it,
  # unless crypttab asks for a TPM unlock. The TPM's contents are untouched.
  if step_on tpm && ! grep -qs 'tpm2-device' /etc/crypttab; then
    note "masking systemd TPM setup"
    quiet sudo systemctl mask systemd-tpm2-setup-early.service systemd-tpm2-setup.service \
      systemd-pcrproduct.service systemd-pcrlogin@.service
  fi
  return 0
}
