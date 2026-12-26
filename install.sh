#!/usr/bin/env bash
# Turns a fresh Arch install into the Singularity desktop. The parts are in
# scripts/install/, the per-app fixes in scripts/apps/, the packages in
# packages/ and the root-owned files in system/. Rerunning is safe.
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# A clone made with --sparse has only the top folder's files so far: the rest
# comes now, and the wallpapers once they are picked.
if [[ ! -d scripts ]]; then
  echo "Downloading Singularity's files…"
  git sparse-checkout set --no-cone '/*' '!/wallpapers/*/' ||
    { echo "couldn't download the rest of the clone" >&2; exit 1; }
fi

# log, note, warn, die, stage, quiet, put, list
source ./scripts/lib.sh
# has CAP, detect_machine, machine_lists, split_repo_aur
source ./scripts/hardware.sh
# choice_add, choice_packages, choose, choice_save, step_on
source ./scripts/choices.sh
for part in packages wallpapers helpers apps boot devices services greeter; do
  source "./scripts/install/$part.sh"
done

usage() {
  cat <<'EOF'
usage: ./install.sh [options] [laptop|desktop|auto]

  --plan      show the profile, the hardware found and the package lists
  --dry-run   open the menu, then show what would be installed
  --setup     set up a system that already has its packages (what setup.sh
              runs): nothing is installed, and boot images, DKMS modules and
              caches are rebuilt whether or not they look current
  --verbose   show every detail instead of only logging it
  --help      show this

--plan and --dry-run change nothing.

On a terminal, a menu offers the optional apps and setup steps first. The
profile is the saved one, else detected from the firmware; name one, or switch
it in the menu's first row. Choices are remembered for later runs and update.sh.
Every run is logged in ~/.local/state/singularity/install.log.
EOF
}

preview=false dry_run=false setup_only=false profile=
while (( $# )); do
  case $1 in
    --plan) preview=true ;;
    --dry-run) dry_run=true ;;
    --setup) setup_only=true ;;
    --verbose) verbose=true ;;
    -h|--help) usage; exit 0 ;;
    laptop|desktop|auto) [[ -z $profile ]] || { usage >&2; exit 2; }; profile=$1 ;;
    *) usage >&2; exit 2 ;;
  esac
  shift
done
select_machine "$profile" || exit $?
if $preview; then machine_plan; exit 0; fi

if [[ $EUID -eq 0 ]]; then
  die "run as your user, not root (sudo is called where it is needed)"
fi
command -v pacman &>/dev/null || die "Singularity installs on Arch Linux only (pacman wasn't found)"

# --- choices -------------------------------------------------------------
# The lists for this machine type and the hardware found; their tagged
# packages and the steps below make the menu. Again for the other profile
# when the menu's Preset row switches it.
build_choices() {
  choice_reset
  mapfile -t lists < <(machine_lists "$machine")
  choice_order=(Browsers "Office & notes" Communication "Media & creative"
    Development AI Gaming Utilities "Shell extras" Wallpapers Fonts Kernel Boot System)
  choice_packages packages/pacman.txt packages/aur.txt "${lists[@]}"

  wallpaper_choices
  choice_add "Shell extras" step:tessera "Tessera icon theme" "a 15 MB download; pick it in Settings > Appearance afterwards" "" optin

  choice_add Kernel kernel:linux "Arch's stock kernel (linux)" "already installed; it stays as a fallback boot entry" "" fixed
  if [[ $machine == desktop ]]; then
    choice_add Kernel step:cachyos-default "Boot the CachyOS kernel by default" "when it is picked above, from its first install on; the stock kernel stays"
    choice_add AI step:ollama-model "Starter Ollama model" "downloads ${OLLAMA_MODEL:-qwen3.5:4b} when Ollama is installed and has no model yet" "" optin
  fi
  choice_add AI step:codex "Codex CLI" "npm's @openai/codex, for the sidebar's Codex tab" "" optin
  choice_add AI step:antigravity "Antigravity CLI" "Google's agy from the AUR, for the sidebar's Antigravity tab" "" optin

  choice_add Boot step:quiet-boot "Quiet boot" "kernel messages and systemd's [ OK ] lines hidden while booting"
  choice_add Boot step:boot-menu "Hidden boot menu" "systemd-boot's menu stays hidden; hold Space while booting to show it" "" optin
  choice_add Boot step:dual-boot "Keep Linux first next to Windows" "with Windows installed, systemd-boot goes back to the front of the firmware's boot order every boot" "" optin
  if feature hibernate-setup; then
    choice_add Boot step:hibernation "Hibernation" "a swapfile the size of RAM; lid-closed suspend hibernates after an hour" "" optin
  fi
  choice_add Boot step:tpm "Skip TPM setup at boot" "masks systemd's TPM key setup (~2s a boot) unless crypttab unlocks with the TPM" "" optin

  choice_add System step:network "Network through iwd and systemd-networkd" "turns NetworkManager and wpa_supplicant off; leave off to keep the network as it is"
  choice_add System step:greeter "Greeter setup" "ly in Singularity's colours, with status lines, monitor handling and Settings' autologin switch"
  choice_add System step:default-apps "Default apps" "files, links and mail open in the apps installed here"
  choice_add System step:app-fixes "App integration" "small theme and window fixes for the apps installed here (listed in docs/INSTALL.md)"
  choice_add System step:zram "Compressed swap in RAM (zram)" "zstd, half of RAM up to 4G; zswap off"
  choice_add System step:paccache "Weekly package cache cleanup" "keeps the last three versions of each package (paccache.timer)"
  choice_add System step:fstrim "Weekly SSD TRIM" "util-linux's fstrim.timer"
  if has ipu6-webcam; then
    choice_add System step:webcam-off "Built-in webcam off" "for Intel IPU6 webcams that don't work and slow the boot down" "" optin
  fi
}
build_choices

if [[ -t 0 && -t 1 ]] && ! $setup_only; then
  while true; do
    choice_preset=$machine rc=0
    if $dry_run; then
      choose "dry run, nothing is installed" "Show what would be installed" || rc=$?
    else
      choose "space picks, Install at the bottom starts" "Install" || rc=$?
    fi
    (( rc == 0 )) && break
    (( rc == 3 )) || die "stopped, nothing installed"
    machine=$choice_preset
    build_choices
  done
  choice_preset=
fi

# what would be installed, then stop: the choices go to a scratch file
if $dry_run; then
  real_choices=$choices_file
  choices_file=$(mktemp)
  choice_save "$real_choices" "$choices_file"
  # show TITLE [ITEM...]
  show() {
    printf '%s%s%s (%d)\n' "$c_bold" "$1" "$c_off" "$(( $# - 1 ))"; shift
    if (( $# )); then echo "$*" | fold -s -w 76 | sed 's/^/    /'; fi
    echo
  }
  all_lists=(packages/pacman.txt packages/aur.txt "${lists[@]}")
  mapfile -t want < <(for f in "${all_lists[@]}"; do wanted "$f"; done)
  new=()
  for p in "${want[@]}"; do [[ -n ${choice_installed[$p]:-} ]] || new+=("$p"); done
  optional=() on=() off=() series=()
  for key in "${choice_keys[@]}"; do
    [[ ${choice_kind[$key]} != fixed ]] || continue
    if [[ $key == step:* ]]; then
      if (( choice_state[$key] )); then on+=("${key#step:}"); else off+=("${key#step:}"); fi
    elif [[ $key == wallpapers:* ]]; then
      if (( choice_state[$key] )); then series+=("${key#*:}"); fi
    elif (( choice_state[$key] )); then
      # shellcheck disable=SC2206  # a list of names
      optional+=(${choice_pkgs[$key]})
    fi
  done
  echo
  log "dry run for a $machine: nothing below is installed or changed"
  echo
  show "Packages to install" "${new[@]}"
  show "Optional packages picked" "${optional[@]}"
  show "Wallpaper series" "${series[@]}"
  show "Setup steps on" "${on[@]}"
  show "Setup steps off" "${off[@]}"
  echo "${#want[@]} packages in all, $(( ${#want[@]} - ${#new[@]} )) of them already installed."
  rm -f "$choices_file"
  exit 0
fi
$setup_only || choice_save "$choices_file" "$choices_file"

# --- the run -------------------------------------------------------------
run_log=${XDG_STATE_HOME:-$HOME/.local/state}/singularity/install.log
mkdir -p "${run_log%/*}"
printf 'Singularity install.sh, %s, %s profile\n' "$(date '+%F %T')" "$machine" > "$run_log"
trap 'rc=$?; (( rc == 0 )) || printf "\n%sstopped before the end.%s Fix what is shown above and rerun; the details are in %s\n" "$c_red" "$c_off" "$run_log" >&2' EXIT

printf '\n%sSingularity%s  %s profile\n' "$c_bold" "$c_off" "$machine"

# Ask for sudo once up front so the rest of the run is unattended.
sudo -v
save_machine

new_kernel=0 aur_failed=0
stage_count=6

if $setup_only; then
  stage "Caches and modules"
  pacman -Qq quickshell-git 2>/dev/null | grep -qx quickshell-git ||
    warn "quickshell-git, which the shell runs on, isn't installed: ./install.sh puts it in"
  run_hooks
else
  stage "Packages"
  install_packages
fi

stage "Dotfiles"
setup_wallpapers || warn "couldn't download the wallpapers picked: rerun ./install.sh"
./link.sh
build_helpers

stage "Apps"
refresh_caches
if step_on default-apps; then set_default_apps; fi
if step_on app-fixes; then fix_apps; fi
install_codex
install_antigravity

stage "Boot and hardware"
boot_detect
setup_boot
install_helpers
setup_dual_boot
tune_devices
if step_on hibernation; then
  setup_hibernation || warn "couldn't set up the hibernation swapfile, so hibernation won't resume"
fi
setup_memory
apply_boot
setup_sleep

stage "Services"
if step_on network; then setup_network; fi
enable_services

stage "Greeter"
setup_greeter

if $setup_only; then ./scripts/pending.sh --record setup; else ./scripts/pending.sh --record; fi

# --- summary -------------------------------------------------------------
[[ -n $(fc-list "UbuntuMono Nerd Font") ]] || warn "the shell's font is missing: install ttf-ubuntu-mono-nerd"
[[ -d /usr/share/icons/kora ]] || warn "the kora icon theme is missing: install kora-icon-theme"
[[ -d /usr/share/icons/Bibata-Modern-Classic ]] ||
  warn "the Bibata-Modern-Classic cursor is missing: pick another under Settings > Appearance > System"
if (( aur_failed )); then
  warn "some AUR packages didn't install: rerun ./install.sh, or yay -S <name> for one at a time"
fi

printf '\n%sSingularity is ready.%s\n\n' "$c_bold" "$c_off"
if (( ${#warnings[@]} )); then
  printf 'To look at:\n'
  for warning in "${warnings[@]}"; do printf '  %s!!%s %s\n' "$c_yellow" "$c_off" "$warning"; done
  echo
fi
if $setup_only; then
  echo "Reboot for boot and kernel changes to apply."
else
  cat <<'EOF'
Reboot, and pick Hyprland in the greeter with the left and right arrow keys.
Then SUPER+K lists the keybinds and SUPER+, opens Settings.

Back at the greeter after logging in? See Troubleshooting in README.md.
EOF
fi
printf '\nLog: %s\n' "$run_log"
