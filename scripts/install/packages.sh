# Singularity - install.sh: packages

# Every package from the lists, and yay to get the AUR's; --setup leaves it out.
install_packages() {
  remove_noctalia_qs

  enable_repos
  if cachyos_wanted && ! pacman -Q linux-cachyos &>/dev/null; then new_kernel=1; fi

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

  collect_packages
  note "package lists: ${lists[*]#packages/}"

  log "installing packages from the repositories"
  # nvidia-open-dkms (built for every kernel) replaces nvidia-open, which
  # conflicts with it and only fits the stock linux
  if [[ " ${repo_pkgs[*]} " == *" nvidia-open-dkms "* ]] && pacman -Q nvidia-open &>/dev/null; then
    log "switching nvidia-open for nvidia-open-dkms"
    sudo pacman -S --noconfirm --ask 4 nvidia-open-dkms
  fi
  sudo pacman -S --needed --noconfirm "${repo_pkgs[@]}"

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
  # through long builds. One that breaks doesn't stop the rest of the install.
  if ! yay -S --needed --sudoloop --answerclean None $(aur_names "${aur_pkgs[@]}"); then
    aur_failed=1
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
