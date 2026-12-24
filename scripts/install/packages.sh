# Singularity - install.sh: packages

# Every package from the lists, and yay to get the AUR's; --setup leaves it out.
install_packages() {
  remove_noctalia_qs

  if multilib_wanted; then enable_multilib; fi
  # linux-cachyos comes from CachyOS's repo
  if cachyos_wanted; then
    enable_cachyos
    pacman -Q linux-cachyos &>/dev/null || new_kernel=1
  fi

  log "updating the system and installing the build tools"
  sudo pacman -Syu --needed --noconfirm base-devel git stow

  if ! command -v yay &>/dev/null; then
    log "building yay, which installs the AUR packages"
    tmp=$(mktemp -d)
    git clone --quiet --depth=1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
    (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
    rm -rf "$tmp"
  fi
  yay --version >/dev/null || die "yay didn't install"

  # Reads a package list, less what the choices turned off, into an array.
  # Not `| xargs`, which gives the child /dev/null as stdin, so any prompt aborts.
  read_list() {
    local -n _out=$1
    mapfile -t _out < <(wanted "$2")
  }

  # the machine's lists (repo and AUR packages mixed), split between pacman and yay
  extra_pkgs=()
  for f in "${lists[@]}"; do
    read_list more "$f"
    extra_pkgs+=("${more[@]}")
  done
  split_repo_aur "${extra_pkgs[@]}"
  note "package lists: ${lists[*]#packages/}"

  log "installing packages from the repositories"
  read_list pacman_pkgs packages/pacman.txt
  pacman_pkgs+=("${repo_pkgs[@]}")
  # nvidia-open-dkms (built for every kernel) replaces nvidia-open, which
  # conflicts with it and only fits the stock linux
  if [[ " ${pacman_pkgs[*]} " == *" nvidia-open-dkms "* ]] && pacman -Q nvidia-open &>/dev/null; then
    log "switching nvidia-open for nvidia-open-dkms"
    sudo pacman -S --noconfirm --ask 4 nvidia-open-dkms
  fi
  if (( ${#pacman_pkgs[@]} > 0 )); then
    sudo pacman -S --needed --noconfirm "${pacman_pkgs[@]}"
  fi

  # No <name>-debug packages from AUR builds, unless makepkg.conf already
  # says something about debug.
  makepkg_conf=${XDG_CONFIG_HOME:-$HOME/.config}/pacman/makepkg.conf
  if ! grep -qs 'debug' "$makepkg_conf"; then
    note "turning off -debug packages for AUR builds"
    mkdir -p "${makepkg_conf%/*}"
    printf '# singularity: no <name>-debug package next to every AUR build\nOPTIONS+=(!debug)\n' >> "$makepkg_conf"
  fi

  log "installing packages from the AUR"
  # Not --noconfirm, so PKGBUILD diffs are shown; --sudoloop keeps sudo alive
  # through long builds.
  machine_aur=("${aur_pkgs[@]}")
  read_list aur_pkgs packages/aur.txt
  aur_pkgs+=("${machine_aur[@]}")
  if (( ${#aur_pkgs[@]} > 0 )); then
    yay -S --needed --sudoloop --answerclean None $(aur_names "${aur_pkgs[@]}") || aur_failed=1
  fi
  # An AUR build breaking should not stop dotfiles and services from being set
  # up. It gets reported again at the end so it cannot be missed.
  if (( aur_failed )); then
    warn "one or more AUR packages failed, continuing"
  fi
}

# What pacman's hooks do after an upgrade, for one that was cut short.
run_hooks() {
  local kernel
  if command -v dkms &>/dev/null; then
    for kernel in /usr/lib/modules/*/pkgbase; do
      kernel=${kernel%/pkgbase}; kernel=${kernel##*/}
      log "building DKMS modules for $kernel"
      quiet sudo dkms autoinstall -k "$kernel" || warn "a DKMS module didn't build for $kernel: see dkms status"
      sudo depmod "$kernel"
    done
  fi
  log "refreshing the MIME, app and icon caches"
  sudo update-mime-database /usr/share/mime || warn "could not refresh the MIME database"
  sudo update-desktop-database -q || warn "could not refresh the app database"
  sudo gtk-update-icon-cache -qtf /usr/share/icons/hicolor || warn "could not refresh the icon cache"
}
