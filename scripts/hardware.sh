# Provisioning entry point. Runtime and installer share the same detector.
source "$(dirname "${BASH_SOURCE[0]}")/../dotfiles/singularity/.config/singularity/platform.sh"

# the package lists that apply here: packages/hardware/CAP.txt for each CAP
# this machine has, packages/MACHINE.txt when there is one, with the gaming
# policy packages/gaming/base.txt and gaming/CAP.txt per GPU found, then
# packages/extras.txt (opt-in, so only what install.sh's menu picked)
machine_lists() {
  local f cap
  for f in packages/hardware/*.txt; do
    [[ -e $f ]] || continue
    cap=${f##*/}; cap=${cap%.txt}
    if has "$cap"; then echo "$f"; fi
  done
  [[ -f packages/$1.txt ]] && echo "packages/$1.txt"
  if feature gaming; then
    echo packages/gaming/base.txt
    for f in packages/gaming/*.txt; do
      cap=${f##*/}; cap=${cap%.txt}
      [[ $cap != base ]] && has "$cap" && echo "$f"
    done
  fi
  echo packages/extras.txt
}

# this machine's packages, as the choices have them
machine_packages() {
  local f
  while read -r f; do wanted "$f"; done < <(machine_lists "${machine:-}")
}

# true when they include one from [multilib]: Steam or a lib32 package
multilib_wanted() { grep -qE '^(steam$|lib32-)' < <(machine_packages); }

# [multilib] on in pacman.conf; databases synced after.
enable_multilib() {
  grep -q '^\[multilib\]' /etc/pacman.conf && return 0
  log "enabling [multilib] in /etc/pacman.conf"
  backup /etc/pacman.conf
  sudo sed -i '/^#\[multilib\]$/,/^#Include/ s/^#//' /etc/pacman.conf
  grep -q '^\[multilib\]' /etc/pacman.conf || { warn "could not enable [multilib]; gaming packages will fail"; return 0; }
  sudo pacman -Sy
}

# true when they include linux-cachyos
cachyos_wanted() { grep -qx linux-cachyos < <(machine_packages); }

# CachyOS's [cachyos] repo (its generic x86-64 build) for linux-cachyos.
# It goes after Arch's repos, so it only adds what Arch doesn't have;
# databases synced after.
enable_cachyos() {
  local key=882DCFE48E2051D48E2562ABF3B607488DB35A47
  grep -q '^\[cachyos\]' /etc/pacman.conf && return 0
  log "adding the CachyOS repository (for the linux-cachyos kernel)"
  if ! { sudo pacman-key --recv-keys "$key" --keyserver hkps://keyserver.ubuntu.com &&
         sudo pacman-key --lsign-key "$key"; }; then
    warn "could not fetch CachyOS's signing key; linux-cachyos will fail to install"
    return 0
  fi
  [[ -f /etc/pacman.d/cachyos-mirrorlist ]] ||
    echo 'Server = https://mirror.cachyos.org/repo/$arch/$repo' | sudo tee /etc/pacman.d/cachyos-mirrorlist >/dev/null
  backup /etc/pacman.conf
  printf '\n[cachyos]\nInclude = /etc/pacman.d/cachyos-mirrorlist\n' | sudo tee -a /etc/pacman.conf >/dev/null
  sudo pacman -Sy
}

# Splits package names into repo_pkgs (in a sync database, for pacman) and
# aur_pkgs (the rest, for yay), so one list can hold both.
split_repo_aur() {
  local p
  local -A repo
  repo_pkgs=() aur_pkgs=()
  while read -r p; do repo[$p]=1; done < <(pacman -Slq 2>/dev/null)
  for p in "$@"; do
    if [[ -n ${repo[$p]:-} ]]; then repo_pkgs+=("$p"); else aur_pkgs+=("$p"); fi
  done
}

# the repositories beyond Arch's that this machine's packages need
enable_repos() {
  if multilib_wanted; then enable_multilib; fi
  if cachyos_wanted; then enable_cachyos; fi
}

# every package wanted here, for pacman (repo_pkgs) and yay (aur_pkgs)
collect_packages() {
  local -a machine_pkgs
  mapfile -t machine_pkgs < <(machine_packages)
  split_repo_aur "${machine_pkgs[@]}"
  mapfile -t -O "${#repo_pkgs[@]}" repo_pkgs < <(wanted packages/pacman.txt)
  mapfile -t -O "${#aur_pkgs[@]}" aur_pkgs < <(wanted packages/aur.txt)
}

# The profile: the one asked for, else the saved one, else the detected one.
select_machine() {
  local requested=${1:-}
  case $requested in
    laptop|desktop) machine=$requested ;;
    auto) machine=$(detect_machine) ;;
    "") machine=$(machine_type) || return ;;
    *) echo "Unknown machine profile: $requested" >&2; return 2 ;;
  esac
}

save_machine() {
  local path=${XDG_STATE_HOME:-$HOME/.local/state}/singularity/machine
  mkdir -p "${path%/*}"
  local temporary
  temporary=$(mktemp "$path.XXXXXX")
  printf '%s\n' "$machine" > "$temporary"
  mv "$temporary" "$path"
}

machine_plan() {
  local cap
  printf 'Profile: %s\nHardware:' "$machine"
  for cap in "${hw_caps[@]}"; do if has "$cap"; then printf ' %s' "$cap"; fi; done
  printf '\nPolicies:'
  for cap in "${platform_features[@]}"; do
    if feature "$cap"; then printf ' %s' "$cap"; fi
  done
  printf '\nPackage lists:\n  packages/pacman.txt\n  packages/aur.txt\n'
  machine_lists "$machine" | sed 's/^/  /'
  printf 'Idle defaults: hypridle-%s.defaults.conf\n' "$machine"
}
