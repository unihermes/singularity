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

# [multilib] on in pacman.conf (Steam and the lib32 drivers live there),
# for the gaming policy; databases synced after.
enable_multilib() {
  feature gaming || return 0
  grep -q '^\[multilib\]' /etc/pacman.conf && return 0
  log "enabling [multilib] in /etc/pacman.conf"
  [[ -f /etc/pacman.conf.singularity.bak ]] || sudo cp /etc/pacman.conf /etc/pacman.conf.singularity.bak
  sudo sed -i '/^#\[multilib\]$/,/^#Include/ s/^#//' /etc/pacman.conf
  grep -q '^\[multilib\]' /etc/pacman.conf || { warn "could not enable [multilib]; gaming packages will fail"; return 0; }
  sudo pacman -Sy
}

# true when this machine's lists (less what the choices turned off) include
# linux-cachyos, i.e. the desktop profile with the kernel left on
cachyos_wanted() {
  local f
  grep -qx linux-cachyos < <(while read -r f; do wanted "$f"; done < <(machine_lists "${machine:-}"))
}

# CachyOS's [cachyos] repo (its generic x86-64 build) for linux-cachyos,
# the default kernel. It goes after Arch's repos, so it only adds what Arch
# doesn't have; databases synced after.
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
  [[ -f /etc/pacman.conf.singularity.bak ]] || sudo cp /etc/pacman.conf /etc/pacman.conf.singularity.bak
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

# First interactive install offers the detected profile; updates reuse it.
select_machine() {
  local requested=${1:-} interactive=${2:-false} detected answer
  case $requested in
    laptop|desktop) machine=$requested ;;
    auto) machine=$(detect_machine) ;;
    "")
      machine=$(machine_type) || return
      if [[ ! -f ${XDG_STATE_HOME:-$HOME/.local/state}/singularity/machine && $interactive == true && -t 0 ]]; then
        detected=$machine
        while true; do
          read -r -p "Machine profile [desktop/laptop] ($detected): " answer || return 1
          case ${answer:-$detected} in
            laptop|desktop) machine=${answer:-$detected}; break ;;
            *) echo 'Choose desktop or laptop.' >&2 ;;
          esac
        done
      fi ;;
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
