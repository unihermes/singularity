#!/usr/bin/env bash
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# log, warn, die, list
source ./scripts/lib.sh
# has CAP, detect_machine, machine_lists, split_repo_aur
source ./scripts/hardware.sh
# choice_add, choice_packages, choose, choice_save
source ./scripts/choices.sh

# put PATH -- installs system/PATH (the repo's root-owned files) at PATH,
# executable where the repo's copy is
put() {
  local mode=644
  [[ -x system$1 ]] && mode=755
  sudo install -D -m "$mode" "system$1" "$1"
}

usage() {
  cat <<'EOF'
usage: ./install.sh [laptop|desktop|auto]
       ./install.sh --plan [laptop|desktop|auto]
       ./install.sh --dry-run [laptop|desktop|auto]
       ./install.sh --setup [laptop|desktop|auto]   (what setup.sh runs)

First interactive install asks for a profile, with firmware detection as the
suggestion; the checklist's first row, Preset, switches it (the desktop adds the
CachyOS kernel and gaming; the laptop keeps Arch's stock kernel). Noninteractive installs use detection. Later runs reuse the saved
choice; auto detects again. --plan previews selection without changing anything.
Hardware-specific packages and fixes still require matching hardware.

On a terminal, a checklist picks the kernel, optional apps and setup steps;
what is turned off is remembered for later runs and update.sh. --dry-run shows
the checklist and what would be installed, then stops, changing nothing.

--setup is for a system that already has its packages: everything but the
installing and upgrading, with the saved choices instead of the checklist.
Boot images, DKMS modules and caches are rebuilt whether or not they look current.
EOF
}

preview=false dry_run=false setup_only=false
case ${1:-} in
  --plan) preview=true; shift ;;
  --dry-run) dry_run=true; shift ;;
  --setup) setup_only=true; shift ;;
esac
case ${1:-} in -h|--help) usage; exit 0 ;; esac
(( $# <= 1 )) || { usage >&2; exit 2; }
select_machine "${1:-}" "$([[ $preview == false ]] && echo true || echo false)" || exit $?
if $preview; then machine_plan; exit 0; fi
log "using the $machine profile"

if [[ $EUID -eq 0 ]]; then
  die "run as your user, not root (sudo is called where it is needed)"
fi
command -v pacman &>/dev/null || die "this is an Arch provisioning script"

# --- choices -------------------------------------------------------------
# The lists for this machine type and the hardware found; their `#?` packages
# and the optional steps below make the checklist. Again for the other profile
# when the menu's Preset row switches it.
build_choices() {
choice_reset
mapfile -t lists < <(machine_lists "$machine")
choice_order=(Kernel Browsers "Office & notes" Communication "Media & creative"
  Development AI Gaming Utilities "Shell extras" Fonts Boot System)
choice_packages packages/pacman.txt packages/aur.txt "${lists[@]}"
choice_add Kernel kernel:linux "Arch's stock kernel (linux)" "already installed; it stays as a fallback boot entry" "" fixed
if cachyos_wanted; then
  choice_add Kernel step:cachyos-default "Boot the CachyOS kernel by default" "the first time it is installed it becomes the default boot entry; the stock kernel stays"
fi
choice_add AI step:codex "Codex CLI" "npm's @openai/codex, for the sidebar's Codex tab"
if printf '%s\n' "${lists[@]}" | grep -qx packages/desktop.txt; then
  choice_add AI step:ollama-model "Starter Ollama model" "downloads ${OLLAMA_MODEL:-qwen3.5:4b} when Ollama has no model yet"
fi
choice_add AI step:claude-theme "Claude Code in Singularity's theme" "picks the shell's theme and the fullscreen renderer, unless you chose others"
choice_add Boot step:quiet-boot "Quiet boot" "kernel messages and systemd's [ OK ] lines hidden while booting"
choice_add Boot step:boot-menu "Hidden boot menu" "systemd-boot's menu stays hidden; hold Space while booting to show it"
choice_add Boot step:dual-boot "Keep Linux first next to Windows" "with Windows installed, systemd-boot goes back to the front of the firmware's boot order every boot"
if feature hibernate-setup; then
  choice_add Boot step:hibernation "Hibernation" "a swapfile the size of RAM; lid-closed suspend hibernates after an hour"
fi
choice_add Boot step:tpm "Skip TPM setup at boot" "masks systemd's TPM key setup (~2s a boot) unless crypttab unlocks with the TPM"
choice_add System step:network "Network through iwd and systemd-networkd" "turns NetworkManager and wpa_supplicant off; leave off to keep the network as it is"
choice_add System step:greeter "Greeter setup" "ly in Singularity's colours, with status lines, monitor handling and Settings' autologin switch"
choice_add System step:default-apps "Default apps" "Thunar, imv, mpv, zathura, VSCodium, Floorp and Thunderbird open their file types"
choice_add System step:zram "Compressed swap in RAM (zram)" "zstd, half of RAM up to 4G; zswap off"
choice_add System step:paccache "Weekly package cache cleanup" "keeps the last three versions of each package (paccache.timer)"
choice_add System step:fstrim "Weekly SSD TRIM" "util-linux's fstrim.timer"
}
build_choices

if [[ -t 0 && -t 1 ]] && ! $setup_only; then
  while true; do
    choice_preset=$machine rc=0
    if $dry_run; then
      choose "$machine profile · dry run, nothing is installed" "Show what would be installed" || rc=$?
    else
      choose "$machine profile" "Install" || rc=$?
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
  show() { printf '\033[1m%s\033[0m (%d)\n' "$1" "$(( $# - 1 ))"; shift; [[ $# -gt 0 ]] && echo "$*" | fold -s -w 76 | sed 's/^/    /'; echo; }
  all_lists=(packages/pacman.txt packages/aur.txt "${lists[@]}")
  echo
  log "dry run for a $machine: nothing below is installed or changed"
  echo
  printf 'Package lists: %s\n\n' "${all_lists[*]}"
  mapfile -t want < <(for f in "${all_lists[@]}"; do wanted "$f"; done)
  mapfile -t extra < <(wanted packages/extras.txt)
  show "Would install" "${want[@]}"
  show "Of those, picked from the extras" "${extra[@]}"
  mapfile -t left < <(for f in "${all_lists[@]}"; do [[ $f == packages/extras.txt ]] || list "$f"; done |
    grep -xF -f <(sed -n 's/^-//p' "$choices_file") || true)
  show "Left out" "${left[@]}"
  on=() off=()
  for key in "${choice_keys[@]}"; do
    [[ $key == step:* ]] || continue
    if skipping "${key}"; then off+=("${key#step:}"); else on+=("${key#step:}"); fi
  done
  show "Steps on" "${on[@]}"
  show "Steps off" "${off[@]}"
  rm -f "$choices_file"
  exit 0
fi
$setup_only || choice_save "$choices_file" "$choices_file"

# Ask for sudo once up front so the rest of the run is unattended.
sudo -v

save_machine

new_kernel=0 aur_failed=0

# Every package from the lists, and yay to get the AUR's; --setup leaves it out.
install_packages() {
remove_noctalia_qs

# Steam and the lib32 drivers need [multilib] (gaming policy only)
skipping steam || enable_multilib
# linux-cachyos, the desktop's default kernel, comes from CachyOS's repo
if cachyos_wanted; then
  enable_cachyos
  pacman -Q linux-cachyos &>/dev/null || new_kernel=1
fi

log "syncing and installing base tooling"
sudo pacman -Syu --needed --noconfirm base-devel git stow

if ! command -v yay &>/dev/null; then
  log "bootstrapping yay"
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  git clone --depth=1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
  (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
  rm -rf "$tmp"
  trap - EXIT
fi
yay --version >/dev/null || die "yay bootstrap failed"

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
log "for this machine: ${lists[*]#packages/}"

log "installing repo packages for a $machine"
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
  log "turning off -debug packages for AUR builds"
  mkdir -p "${makepkg_conf%/*}"
  printf '# singularity: no <name>-debug package next to every AUR build\nOPTIONS+=(!debug)\n' >> "$makepkg_conf"
fi

log "installing AUR packages"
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
      sudo dkms autoinstall -k "$kernel" || warn "a DKMS module didn't build for $kernel: see dkms status"
      sudo depmod "$kernel"
    done
  fi
  log "refreshing the MIME, app and icon caches"
  sudo update-mime-database /usr/share/mime || warn "could not refresh the MIME database"
  sudo update-desktop-database -q || warn "could not refresh the app database"
  sudo gtk-update-icon-cache -qtf /usr/share/icons/hicolor || warn "could not refresh the icon cache"
}

if $setup_only; then
  pacman -Qq quickshell-git 2>/dev/null | grep -qx quickshell-git ||
    warn "quickshell-git, which the shell runs on, isn't installed: ./install.sh puts it in"
  run_hooks
else
  install_packages
fi

log "linking dotfiles"
./link.sh

# needs_build OUT KEY SRC...: true when OUT is missing, older than a source, or
# was built under a different KEY (compiler/Qt version, recorded in the cache).
build_stamps="${XDG_CACHE_HOME:-$HOME/.cache}/singularity/build-stamps"
needs_build() {
  local out=$1 key=$2 src; shift 2
  [[ -x $out && "$(cat "$build_stamps/${out##*/}" 2>/dev/null)" == "$key" ]] || return 0
  for src; do [[ $src -nt $out ]] && return 0; done
  return 1
}
record_build() { mkdir -p "$build_stamps" && printf '%s' "$2" > "$build_stamps/${1##*/}"; }

log "building alttab-relay"
# alttab-relay: ALT+Tab's fast path to Quickshell (alttab-relay.cpp). It
# depends on an unversioned wire format and -mno-direct-extern-access, so a
# failure only warns: alttab-ipc.sh falls back to `qs ipc call`.
alttab_dir="dotfiles/hypr/.config/hypr"
alttab_key="$(g++ -dumpfullversion) qt$(pkg-config --modversion Qt6Core)"
if ! needs_build "$alttab_dir/alttab-relay" "$alttab_key" "$alttab_dir/alttab-relay.cpp"; then
  log "alttab-relay is up to date"
elif g++ -std=c++20 -O2 -mno-direct-extern-access \
    "$alttab_dir/alttab-relay.cpp" -o "$alttab_dir/alttab-relay" \
    $(pkg-config --cflags --libs Qt6Core Qt6Network); then
  record_build "$alttab_dir/alttab-relay" "$alttab_key"
  log "alttab-relay built"
else
  warn "alttab-relay failed to build -- alttab-ipc.sh will fall back to \`qs ipc call\` (slower, but works)"
fi

log "building display-curve"
# display-curve: a lifted tone curve for the displays display-fixes.lua lists;
# a failure only warns.
curve_dir="dotfiles/hypr/.config/hypr"
curve_key="$(cc -dumpfullversion) wayland$(pkg-config --modversion wayland-client)"
curve_gen=$(mktemp -d)
if ! needs_build "$curve_dir/display-curve" "$curve_key" \
    "$curve_dir/display-curve.c" "$curve_dir/wlr-gamma-control-unstable-v1.xml"; then
  log "display-curve is up to date"
elif wayland-scanner client-header "$curve_dir/wlr-gamma-control-unstable-v1.xml" \
      "$curve_gen/wlr-gamma-control-unstable-v1-client-protocol.h" \
    && wayland-scanner private-code "$curve_dir/wlr-gamma-control-unstable-v1.xml" "$curve_gen/protocol.c" \
    && cc -O2 -I"$curve_gen" "$curve_dir/display-curve.c" "$curve_gen/protocol.c" \
      -o "$curve_dir/display-curve" -lwayland-client -lm; then
  record_build "$curve_dir/display-curve" "$curve_key"
  log "display-curve built"
else
  warn "display-curve failed to build -- displays listed in display-fixes.lua keep their own tone curve"
fi
rm -rf "$curve_gen"

log "applying system settings"
fc-cache -f
gtk-update-icon-cache -f /usr/share/icons/kora 2>/dev/null || true
xdg-user-dirs-update || true
# Thunar names / "linux" rather than "File System" (en_US locale)
sudo msgfmt -o /usr/share/locale/en_US/LC_MESSAGES/thunar.mo \
  system/usr/share/locale/en_US/LC_MESSAGES/thunar.po

if ! skipping step:default-apps; then
  xdg-mime default thunar.desktop inode/directory
  xdg-mime default org.pwmt.zathura.desktop application/pdf
  xdg-settings set default-url-scheme-handler file thunar.desktop || true

  # Image and media types are claimed by name (zathura's plugin lists images
  # too). A handler is only recorded once its .desktop exists.
  set_default() {
    local desktop=$1; shift
    if ! [[ -f /usr/share/applications/$desktop || -f $HOME/.local/share/applications/$desktop ]]; then
      warn "$desktop is not installed -- leaving ${*} to whatever claims them"
      return
    fi
    local type
    for type in "$@"; do xdg-mime default "$desktop" "$type" || true; done
  }

  set_default imv.desktop image/png image/jpeg image/gif image/webp image/bmp \
    image/tiff image/svg+xml
  set_default mpv.desktop video/mp4 video/x-matroska video/webm video/quicktime \
    video/x-msvideo audio/mpeg audio/flac audio/ogg audio/x-wav audio/mp4

  # structured text inherits from text/plain only, so it's named outright
  set_default codium.desktop application/json application/xml application/x-yaml

  # Browser and mail only when nothing has claimed them yet, so a later choice
  # survives reruns.
  unclaimed() { [[ -z $(xdg-mime query default "$1" 2>/dev/null) ]]; }
  if unclaimed x-scheme-handler/https; then
    set_default floorp.desktop x-scheme-handler/http x-scheme-handler/https text/html \
      application/xhtml+xml
    [[ -f /usr/share/applications/floorp.desktop ]] && { xdg-settings set default-web-browser floorp.desktop || true; }
  fi
  if unclaimed x-scheme-handler/mailto; then
    set_default org.mozilla.Thunderbird.desktop x-scheme-handler/mailto message/rfc822
  fi
fi

# Codex CLI for the sidebar's Codex tab: npm's package is the maintained one
# (the AUR has only forks and stale -git builds).
if ! $setup_only && ! skipping step:codex && ! command -v codex &>/dev/null; then
  log "installing the Codex CLI"
  sudo npm install -g @openai/codex || warn "could not install the Codex CLI (sudo npm install -g @openai/codex)"
fi

# Claude Code: selects the Singularity theme the shell writes (unless one
# was picked with /theme) and the fullscreen renderer (unless /tui picked one).
skipping step:claude-theme || python3 - <<'PY' || warn "could not set up Claude Code -- pick Singularity under /theme, then /tui fullscreen"
import json, os
path = os.path.expanduser("~/.claude/settings.json")
try:
    with open(path) as f:
        settings = json.load(f)
except FileNotFoundError:
    settings = {}
before = dict(settings)
if settings.get("theme", "dark") == "dark":
    settings["theme"] = "custom:singularity"
settings.setdefault("tui", "fullscreen")
if settings != before:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".new", "w") as f:
        json.dump(settings, f, indent=2)
        f.write("\n")
    os.replace(path + ".new", path)
PY

# --- kernel command line -------------------------------------------------
# Per boot loader: a UKI's /etc/kernel/cmdline, systemd-boot's options lines,
# or GRUB_CMDLINE_LINUX_DEFAULT. Changes go through edit_cmdline, files are
# backed up first, and the image or grub.cfg is rebuilt once at the end.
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
cmdline_changed=0
rebuild_initramfs=0
if $setup_only; then rebuild_initramfs=1; fi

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

# --- boot verbosity ------------------------------------------------------
# Quiet by default; BOOT_VERBOSE=1 ./install.sh brings systemd's [ OK ] lines
# back for debugging a hang.
BOOT_VERBOSE=${BOOT_VERBOSE:-0}
if skipping step:quiet-boot && (( ! BOOT_VERBOSE )); then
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
  log "removing the Arch splash from ${preset##*/}"
  [[ -f $preset.singularity.bak ]] || sudo cp "$preset" "$preset.singularity.bak"
  sudo sed -i -E '/^[^#]/ s/ ?--splash[= ][^ "'\'']*//' "$preset"
  rebuild_initramfs=1
done

# systemd-boot's menu hidden (hold Space to show it); an EFI-variable timeout
# would beat loader.conf, so it's cleared
esp=$(sudo bootctl -p 2>/dev/null || true)
loaderconf=$esp/loader/loader.conf
if ! skipping step:boot-menu && [[ -n $esp ]] && sudo test -f "$loaderconf" && ! sudo grep -Eqx 'timeout[[:space:]]+0' "$loaderconf"; then
  log "hiding the boot menu"
  sudo test -f "$loaderconf.singularity.bak" || sudo cp "$loaderconf" "$loaderconf.singularity.bak"
  sudo sed -i -E '/^[[:space:]]*timeout([[:space:]]|$)/d' "$loaderconf"
  echo 'timeout 0' | sudo tee -a "$loaderconf" >/dev/null
fi
if ! skipping step:boot-menu && [[ -e /sys/firmware/efi/efivars/LoaderConfigTimeout-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f ]]; then
  sudo bootctl set-timeout "" || true
fi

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
  if [[ $kernel == linux-cachyos ]] && (( new_kernel )) && [[ -n $entry ]] && ! skipping step:cachyos-default; then
    log "making linux-cachyos the default boot entry"
    sudo bootctl set-default "$entry" || warn "could not make $entry the default"
  fi
done

# The pkexec helpers live in /usr/local/lib/singularity, off PATH, so they
# don't turn up in shell completion; remove copies from the old location.
for old in singularity-remove singularity-vpn singularity-boot singularity-charge \
           singularity-autologin linux-bootmgr-first; do
  [[ -e /usr/local/bin/$old ]] && sudo rm -f "/usr/local/bin/$old"
done

# singularity-remove: removes packages the user installed, with their unused
# dependencies, for Settings > Software Update, through pkexec.
log "installing the package removal helper"
put /usr/local/lib/singularity/singularity-remove
put /usr/share/polkit-1/actions/org.singularity.remove.policy

# singularity-vpn: brings the WireGuard tunnel up or down and sets the kill
# switch, for the VPN module through pkexec. Keeps only a config's tunnel
# keys, so nothing in one runs as root.
log "installing the VPN helper"
put /usr/local/lib/singularity/singularity-vpn
put /usr/share/polkit-1/actions/org.singularity.vpn.policy

# Floorp's autoconfig (floorp.cfg): it saves its windows' real size, not the
# maximized state Hyprland reports, so a new window opens at full size rather
# than small in the corner. Files Floorp's package doesn't own, so updates keep them.
if [[ -d /usr/lib/floorp ]]; then
  log "installing Floorp's window size config"
  put /usr/lib/floorp/defaults/pref/autoconfig.js
  put /usr/lib/floorp/floorp.cfg
fi

# singularity-boot: lists systemd-boot's entries and sets the default
# (LoaderEntryDefault, or Windows' own entry first in the firmware BootOrder)
# for Settings > Startup, through pkexec with a polkit
# action for the local session. Root-owned in /usr/local/lib/singularity, off PATH.
if [[ -n $esp ]]; then
  log "installing the boot entry helper"
  put /usr/local/lib/singularity/singularity-boot
  put /usr/share/polkit-1/actions/org.singularity.boot.policy
fi

# Dual boot: Windows moves its Boot Manager back to the front of the
# firmware boot order; linux-bootmgr-first puts systemd-boot first again at
# every boot.
if [[ -n $esp && -d /sys/firmware/efi ]]; then
  $setup_only || sudo pacman -S --needed --noconfirm efibootmgr >/dev/null
  if ! skipping step:dual-boot && efibootmgr 2>/dev/null | grep -q 'Windows Boot Manager'; then
    log "keeping systemd-boot first in the firmware boot order"
    put /usr/local/lib/singularity/linux-bootmgr-first
    put /etc/systemd/system/linux-bootmgr-first.service
    sudo systemctl daemon-reload
    sudo systemctl enable linux-bootmgr-first.service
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
mkconf=/etc/mkinitcpio.conf
# early_modules MODULE... -- adds whichever aren't there yet to MODULES=().
early_modules() {
  local m missing=()
  [[ -f $mkconf ]] || return 0
  for m in "$@"; do
    grep -Eq "^MODULES=\(.*\<$m\>" "$mkconf" || missing+=("$m")
  done
  (( ${#missing[@]} )) || return 0
  log "loading ${missing[*]} from the initramfs"
  [[ -f $mkconf.singularity.bak ]] || sudo cp "$mkconf" "$mkconf.singularity.bak"
  if grep -q '^MODULES=(' "$mkconf"; then
    sudo sed -i -E "s/^MODULES=\(([^)]*)\)/MODULES=(\1 ${missing[*]})/; s/^MODULES=\( /MODULES=(/" "$mkconf"
  else
    echo "MODULES=(${missing[*]})" | sudo tee -a "$mkconf" >/dev/null
  fi
  rebuild_initramfs=1
}
if has ipu6-webcam; then
  early_modules vfat mac_hid mousedev joydev
fi

# --- nvidia (desktop) ----------------------------------------------------
# nvidia loaded from the initramfs, so it takes over before the greeter; the
# kms hook is dropped, as it only added a 2s amdgpu wait.
if feature early-nvidia && pacman -Q nvidia-open &>/dev/null; then
  early_modules nvidia nvidia_modeset nvidia_uvm nvidia_drm
  if grep -Eq '^HOOKS=\(.*\<kms\>' "$mkconf"; then
    log "leaving the integrated GPU out of the initramfs"
    [[ -f $mkconf.singularity.bak ]] || sudo cp "$mkconf" "$mkconf.singularity.bak"
    sudo sed -i -E '/^HOOKS=/ { s/ kms\>//; s/\(kms /(/ }' "$mkconf"
    rebuild_initramfs=1
  fi
fi

# --- SATA probing (desktop) ----------------------------------------------
# The B650's AHCI asks for staggered spin-up (~0.3s per empty port);
# probing in parallel is fine for SSDs.
if feature parallel-sata; then
  edit_cmdline libahci.ignore_sss "libahci.ignore_sss=1"
fi

# --- fans (desktop) ------------------------------------------------------
# it87 for the B650I's fan headers needs ACPI's port claim ignored, or
# CoolerControl sees only the GPU fans. Loaded at boot, not in the initramfs.
fanconf=/etc/modprobe.d/singularity-it87.conf
fanload=/etc/modules-load.d/singularity-it87.conf
if has ite-superio && ! grep -qs 'ignore_resource_conflict=1' "$fanconf"; then
  log "setting up the motherboard fan driver"
  echo 'options it87 ignore_resource_conflict=1' | sudo tee "$fanconf" >/dev/null
  echo 'it87' | sudo tee "$fanload" >/dev/null
  sudo modprobe it87 || warn "it87 did not load -- is it87-dkms-git built? see dkms status"
fi

# --- panel self refresh --------------------------------------------------
# PSR off: this Alder Lake panel stays black after a resume. A modprobe.d
# option, so cmdline rewrites can't drop it.
psrconf=/etc/modprobe.d/singularity-i915.conf
if has intel-panel && ! grep -qs 'enable_psr=0' "$psrconf"; then
  log "disabling i915 panel self refresh"
  echo 'options i915 enable_psr=0' | sudo tee "$psrconf" >/dev/null
  rebuild_initramfs=1
fi

# --- webcam (off) --------------------------------------------------------
# The IPU6 webcam stack is blacklisted: ~10s of stalled module loading at
# boot, and a kernel oops at shutdown after hibernation.
vscconf=/etc/modprobe.d/singularity-vsc.conf
vscmods=(mei_vsc ivsc_csi ivsc_ace intel_ipu6 ov01a10)
if has ipu6-webcam && [[ "$(cat "$vscconf" 2>/dev/null)" != "$(printf 'blacklist %s\n' "${vscmods[@]}")" ]]; then
  log "switching the webcam off"
  printf 'blacklist %s\n' "${vscmods[@]}" | sudo tee "$vscconf" >/dev/null
  rebuild_initramfs=1
fi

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
    log "adding the resume hook to the initramfs"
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
hibernation() { feature hibernate-setup && ! skipping step:hibernation; }
if hibernation; then
  setup_hibernation || warn "couldn't set up the hibernation swapfile, so hibernation won't resume"
fi

# --- reboot watchdog -----------------------------------------------------
# systemd arms the hardware watchdog for 10 minutes on every reboot, and it
# keeps running through the firmware's POST; off here.
put /etc/systemd/system.conf.d/singularity.conf
sudo systemctl daemon-reload

# --- zram ----------------------------------------------------------------
# Compressed swap in RAM (zstd, half of RAM up to 4G), above any swapfile in
# priority. zswap off, as it would compress pages on their way to zram.
if ! skipping step:zram && [[ ! -f /etc/systemd/zram-generator.conf ]] && pacman -Q zram-generator &>/dev/null; then
  log "setting up zram swap"
  put /etc/systemd/zram-generator.conf
  sudo systemctl daemon-reload
  sudo systemctl start systemd-zram-setup@zram0.service || warn "zram did not start; it will from the next boot"
fi
if [[ -f /etc/systemd/zram-generator.conf ]]; then
  edit_cmdline zswap.enabled "zswap.enabled=0"
fi

# Everything above that changed what the boot reads, applied once.
if (( cmdline_changed )); then
  case $cmdline_mode in
    plain) rebuild_initramfs=1 ;;
    grub)  log "regenerating grub.cfg"; sudo grub-mkconfig -o /boot/grub/grub.cfg ;;
  esac
fi
if (( rebuild_initramfs )); then
  log "rebuilding the initramfs"
  sudo mkinitcpio -P || {
    df -h "${esp:-/boot}" >&2 || true
    die "a boot image didn't build (see above; often a full boot partition). Fix that and rerun before rebooting"
  }
fi

# Links behind Intel VMD stay at full power when the firmware denies ASPM,
# which keeps s2idle out of S0ix; the hook turns ASPM L1 on around each sleep.
put /usr/lib/systemd/system-sleep/singularity-vmd-aspm
put /usr/lib/systemd/system-sleep/singularity-hibernate-window

# Suspend lasts 55 min before hibernating (lid.sh suspends after 5 min and
# wants 1 h in all; change both together).
sleepconf=/etc/systemd/sleep.conf.d/singularity.conf
if hibernation && ! grep -qsx 'HibernateDelaySec=55min' "$sleepconf"; then
  log "hibernating after 55 min of lid-closed suspend"
  sudo mkdir -p "${sleepconf%/*}"
  printf '[Sleep]\nHibernateDelaySec=55min\n' | sudo tee "$sleepconf" >/dev/null
fi

# The hibernation image capped at 4G, so the kernel drops cache before the
# snapshot and resume (single-threaded LZO; Arch has no LZ4) stays quick.
imageconf=/etc/tmpfiles.d/singularity-hibernate.conf
image_size=4294967296
if hibernation && ! grep -qs "image_size .* $image_size\$" "$imageconf"; then
  log "capping the hibernation image at $((image_size / 1024 ** 3))G"
  printf 'w /sys/power/image_size - - - - %s\n' "$image_size" \
    | sudo tee "$imageconf" >/dev/null
  sudo systemd-tmpfiles --create "$imageconf"
fi

# The touchpad can't wake the machine: its GPIO interrupt kept bouncing
# s2idle back out. lid.sh's stay_dark() catches the strays.
touchpadrule=/etc/udev/rules.d/90-singularity-touchpad-wake.rules
if has i2c-touchpad && ! grep -qs 'i2c_hid_acpi' "$touchpadrule"; then
  log "disarming the touchpad as a wake source"
  sudo mkdir -p "${touchpadrule%/*}"
  printf '%s\n' \
    'ACTION=="add|change", SUBSYSTEM=="i2c", DRIVER=="i2c_hid_acpi", ATTR{power/wakeup}="disabled"' \
    | sudo tee "$touchpadrule" >/dev/null
  sudo udevadm control --reload
  sudo udevadm trigger --subsystem-match=i2c --action=change
fi

# singularity-charge: the Dell BIOS's charge mode and Custom limits, via
# dell_laptop, for Settings > Power & Idle through pkexec. Takes only a mode
# and two numbers; root-owned in /usr/local/lib/singularity, off PATH.
if has charge-modes; then
  log "installing the battery charge helper"
  put /usr/local/lib/singularity/singularity-charge
  put /usr/share/polkit-1/actions/org.singularity.charge.policy
fi

log "enabling services"

# seatd: through logind, Hyprland could ask for the touchpad before logind
# had it, and never retried.
put /etc/systemd/system/seatd.service.d/singularity.conf
sudo systemctl daemon-reload
sudo systemctl enable --now seatd.service
sudo usermod -aG seat "$USER"

# Network: iwd (Wi-Fi), systemd-networkd (addresses, DHCP config only when
# none exists), systemd-resolved (DNS). Both links count towards online, so
# timesyncd works on either. Left as it is when the choices turn it off.
if ! skipping step:network; then
  if ! compgen -G "/etc/systemd/network/*.network" >/dev/null; then
    log "adding DHCP configs for systemd-networkd"
    if has wifi; then put /etc/systemd/network/25-wireless.network; fi
    put /etc/systemd/network/20-wired.network
  elif [[ $(cat /etc/systemd/network/20-wired.network 2>/dev/null) == $'[Match]\nType=ether\n\n[Link]\nRequiredForOnline=no\n\n[Network]\nDHCP=yes' ]]; then
    # The config an earlier install.sh wrote, unedited: bring it up to date.
    log "letting the wired link count towards being online"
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
      sudo systemctl disable "$unit"
      if [[ $unit == NetworkManager.service ]]; then
        warn "NetworkManager is off from the next boot: join Wi-Fi again from the bar"
      fi
    fi
  done
  # LLMNR is a Windows-era name lookup that resolved answers on every interface
  # (port 5355). Nothing here uses it; mDNS (.local names) stays on.
  put /etc/systemd/resolved.conf.d/singularity.conf
  sudo systemctl enable --now systemd-networkd systemd-resolved
  if has wifi; then
    sudo systemctl enable --now iwd
  fi
  sudo systemctl try-reload-or-restart systemd-resolved
  # resolv.conf onto resolved's stub, once it's running (a symlink is left)
  if [[ ! -L /etc/resolv.conf ]]; then
    [[ -f /etc/resolv.conf ]] && sudo cp /etc/resolv.conf /etc/resolv.conf.singularity.bak
    sudo ln -sf ../run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
  fi
fi

# The user units linked from dotfiles/systemd are new to the user manager.
systemctl --user daemon-reload || true
systemctl --user enable --now pipewire pipewire-pulse wireplumber ||
  warn "could not enable the pipewire user units"

# Weekly paccache (pacman-contrib) keeps the last three versions of each
# package, enough to downgrade from, so the cache stops growing forever.
skipping step:paccache || sudo systemctl enable --now paccache.timer
# Weekly TRIM of mounted SSDs (util-linux's timer, off by default)
skipping step:fstrim || sudo systemctl enable --now fstrim.timer

# Docker and libvirt sockets for the opt-in extras, the user in their
# groups; Syncthing as a user service.
if pacman -Q docker &>/dev/null; then
  log "enabling docker"
  sudo systemctl enable --now docker.socket
  sudo usermod -aG docker "$USER"
fi
if pacman -Q libvirt &>/dev/null; then
  log "enabling libvirt"
  sudo systemctl enable --now libvirtd.socket
  sudo usermod -aG libvirt "$USER"
fi
if pacman -Q syncthing &>/dev/null; then
  systemctl --user enable --now syncthing.service || warn "could not enable syncthing"
fi

# gamemoderun only reaches its CPU governor and priority tweaks for members
if feature gaming && getent group gamemode >/dev/null; then
  sudo usermod -aG gamemode "$USER"
fi

# Nothing enables BlueZ on a Minimal install, and the bar's Bluetooth module
# and the pairing agent below both need its daemon.
if has bluetooth; then
  sudo systemctl enable --now bluetooth.service
fi
# a unit is installed if `systemctl cat` finds it, or its file exists
# (templates)
have_unit() {
  systemctl cat "$1" &>/dev/null     || [[ -f /usr/lib/systemd/system/$1 || -f /etc/systemd/system/$1 ]]
}

# power-profiles-daemon drives platform_profile and EPP together (this laptop
# booted into "quiet"); not TLP, which the bar can't switch
if have_unit power-profiles-daemon.service; then
  log "enabling power-profiles-daemon"
  sudo systemctl enable --now power-profiles-daemon.service
  # Desktop: Power Saver boosts the CPU while a game runs (PPD caps it at base clock)
  if [[ $machine == desktop ]]; then
    put /usr/local/lib/singularity/singularity-cpu-boost
    put /etc/systemd/system/singularity-cpu-boost.service
    sudo systemctl daemon-reload
    sudo systemctl enable --now singularity-cpu-boost.service
  fi
fi

# Ollama for the sidebar's local engine, with a 32768-token context (its
# default is too small for coding tools).
if have_unit ollama.service; then
  log "enabling ollama"
  put /etc/systemd/system/ollama.service.d/context.conf
  sudo systemctl daemon-reload
  sudo systemctl enable --now ollama.service
  # One small model so the Ollama tab has something to run, only when none is
  # there yet; OLLAMA_MODEL=name picks another, OLLAMA_MODEL=none skips it.
  ollama_model=${OLLAMA_MODEL:-qwen3.5:4b}
  if [[ $ollama_model != none ]] && ! $setup_only && ! skipping step:ollama-model && command -v ollama &>/dev/null; then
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
  log "enabling coolercontrold"
  sudo systemctl enable --now coolercontrold.service
elif ! feature cooling && systemctl is-enabled -q coolercontrold.service 2>/dev/null; then
  log "disabling desktop cooling for the laptop profile"
  sudo systemctl disable --now coolercontrold.service
fi

# the BlueZ pairing agent, a user service (see its unit)
if has bluetooth && command -v bt-agent &>/dev/null; then
  log "enabling the bluetooth pairing agent"
  systemctl --user enable --now bt-agent.service ||
    warn "could not enable the bluetooth pairing agent"
fi

# restores the Bluetooth adapter's power state (see the unit)
if has bluetooth; then
  log "enabling Bluetooth power state restore"
  systemctl --user enable --now bt-power-restore.service ||
    warn "could not enable Bluetooth power state restore"
fi

# puts Equicord back after Discord updates itself (see the script)
if command -v equicord &>/dev/null; then
  log "enabling the Equicord re-patch watcher"
  systemctl --user enable --now equicord-repatch.path ||
    warn "could not enable the Equicord re-patch watcher"
fi

# Rounded icon tiles for Steam games as they install (tools/game-tile.py)
if command -v steam &>/dev/null; then
  log "enabling the Steam game tile watcher"
  systemctl --user enable --now game-tiles.path ||
    warn "could not enable the Steam game tile watcher"
fi


# iwd as Type=exec, so the greeter doesn't wait out its module stall
if has wifi && have_unit iwd.service; then
  log "stopping ly from waiting on iwd"
  put /etc/systemd/system/iwd.service.d/singularity.conf
  sudo systemctl daemon-reload
fi

# TPM SRK setup masked (~2s a boot, unused), with the pcr units that need it,
# unless crypttab asks for a TPM unlock. The TPM's contents are untouched.
if ! skipping step:tpm && ! grep -qs 'tpm2-device' /etc/crypttab; then
  log "masking systemd TPM setup"
  sudo systemctl mask systemd-tpm2-setup-early.service systemd-tpm2-setup.service \
    systemd-pcrproduct.service systemd-pcrlogin@.service
fi

# Display manager, enabled for next boot (not --now, which would take the
# VT). ly 1.x's unit is a template (ly@tty2), 0.x's plain.
dm_unit=""
if have_unit ly@.service; then
  dm_unit="ly@tty2.service"
elif have_unit ly.service; then
  dm_unit="ly.service"
fi

if [[ -n $dm_unit ]]; then
  sudo systemctl enable "$dm_unit"
  # ly owns the VT it runs on, so the getty there has to go or the two fight
  # over tty2 and you get a garbled or flickering greeter.
  if [[ $dm_unit == ly@* ]]; then
    sudo systemctl disable getty@tty2.service &>/dev/null || true
  fi
  # Minimal leaves the default target at multi-user, where ly never starts
  if [[ $(systemctl get-default) != graphical.target ]]; then
    log "switching default boot target to graphical.target"
    sudo systemctl set-default graphical.target
  fi

  # The greeter in Singularity: the VT has no true colour, so its 16-slot
  # palette becomes the ramp (red and green as alert and good) and ly picks
  # slots by index.
  if ! skipping step:greeter && [[ -f /etc/ly/config.ini ]]; then
    log "theming ly"
    put /etc/ly/singularity.sh
    # The console sizes to its smallest screen, so outputs.sh holds monitors
    # smaller than the largest (and any named video=<connector>:d) off it,
    # hands them to the session at login and holds them off again at logout.
    put /etc/ly/outputs.sh
    put /etc/ly/login.sh
    tmp=$(mktemp)
    echo '%wheel ALL=(root) NOPASSWD: /etc/ly/outputs.sh on' > "$tmp"
    if sudo visudo -cqf "$tmp"; then
      sudo install -m 440 "$tmp" /etc/sudoers.d/singularity-ly
    else
      warn "sudoers rule for /etc/ly/outputs.sh did not validate, held-off monitors stay off after login"
    fi
    rm -f "$tmp"
    # the greeter's status lines (root, before login), the battery's and
    # Wi-Fi's only where there is one
    ly_lines=kernel
    has wifi && ly_lines="wifi $ly_lines"
    has battery && ly_lines="battery power $ly_lines"
    ly_lines="$ly_lines last"
    put /etc/ly/info.sh
    # Keys edited in place, so pacman keeps taking upstream's new options.
    # Colour ids are 1-based; a 0x01 top byte is bold (the bright half).
    set_ly() {
      local key=$1 value=$2 esc
      # the clock format has a | in it, the sed delimiter
      esc=${value//\\/\\\\}; esc=${esc//|/\\|}; esc=${esc//&/\\&}
      if sudo grep -q "^$key = " /etc/ly/config.ini; then
        sudo sed -i "s|^$key = .*|$key = $esc|" /etc/ly/config.ini
      else
        echo "$key = $value" | sudo tee -a /etc/ly/config.ini >/dev/null
      fi
    }
    [[ -f /etc/ly/config.ini.singularity.bak ]] ||
      sudo cp /etc/ly/config.ini /etc/ly/config.ini.singularity.bak
    set_ly start_cmd /etc/ly/singularity.sh
    set_ly login_cmd /etc/ly/login.sh
    set_ly logout_cmd /etc/ly/outputs.sh
    set_ly full_color false
    set_ly bg 0x00000001            # slot 0, base   #0b0b0b
    set_ly fg 0x00000008            # slot 7, text   #d0e2fa (pale blue)
    set_ly border_fg 0x01000001     # slot 8, border #303030
    set_ly error_bg 0x00000001
    set_ly error_fg 0x00000002      # slot 1, alert  #a87676
    # our section goes last: set_ly would file new keys under it
    sudo sed -i '/^# singularity status lines/,$d' /etc/ly/config.ini
    set_ly clock '%a %-d %b  %H:%M'
    set_ly hide_version_string true
    set_ly animation none
    set_ly edge_margin 1
    set_ly asterisk 0x2022          # •
    # ly trims plain spaces off values, so the title is padded with no-break
    # spaces to keep it off the box's corner
    set_ly box_title $' singularity '
    {
      echo '# singularity status lines, bottom-right; refresh is in clock ticks (seconds)'
      for line in $ly_lines; do
        case $line in battery) refresh=30 ;; power|wifi) refresh=10 ;; *) refresh=0 ;; esac
        printf '[lbl:%s]\ncmd = /etc/ly/info.sh %s\nrefresh = %s\n' "$line" "$line" "$refresh"
      done
    } | sudo tee -a /etc/ly/config.ini >/dev/null

    # singularity-autologin: ly's autologin on/off for Settings > Startup,
    # for the pkexec caller only (PKEXEC_UID), never an argument.
    put /usr/local/lib/singularity/singularity-autologin
    put /usr/share/polkit-1/actions/org.singularity.autologin.policy
  fi
else
  warn "no ly unit found. Units the package ships:"
  pacman -Ql ly 2>/dev/null | grep '\.service$' || warn "  (none)"
fi

log "verifying font and icon names actually resolve"
fc-match sans-serif
fc-match serif
fc-match monospace
[[ -n $(fc-list "UbuntuMono Nerd Font") ]] || warn "UbuntuMono Nerd Font not found: install ttf-ubuntu-mono-nerd"
[[ -d /usr/share/icons/kora ]] || warn "kora icon theme not found in /usr/share/icons"
if [[ ! -d /usr/share/icons/Bibata-Modern-Classic ]]; then
  warn "Bibata-Modern-Classic not found. Variants actually installed:"
  ls /usr/share/icons 2>/dev/null | grep -i bibata || warn "  (none)"
  warn "pick one under Settings > Appearance > System > Cursor"
fi

if (( aur_failed )); then
  warn "AUR packages did not all install. Rerun ./install.sh, or install the"
  warn "failures one at a time with: yay -S <name>"
fi

if $setup_only; then
  log "done. Reboot for boot and kernel changes to apply"
  exit 0
fi

cat <<'EOF'

done. reboot, and ly will greet you -- pick Hyprland from the session list
with the left/right arrow keys.

If Hyprland does not start you land back at the greeter with no explanation.
Drop to a TTY with ctrl+alt+F3, log in, and run it by hand to see the error:

    Hyprland
    hyprctl configerrors
EOF
