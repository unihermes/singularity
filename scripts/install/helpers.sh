# Singularity - install.sh: the shell's compiled and root-owned helpers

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

# The two small programs the dotfiles bring as source.
build_helpers() {
  log "building the shell's helpers"
  # alttab-relay: ALT+Tab's fast path to Quickshell (alttab-relay.cpp). It
  # depends on an unversioned wire format and -mno-direct-extern-access, so a
  # failure only warns: alttab-ipc.sh falls back to `qs ipc call`.
  alttab_dir="dotfiles/hypr/.config/hypr"
  alttab_key="$(g++ -dumpfullversion) qt$(pkg-config --modversion Qt6Core)"
  if ! needs_build "$alttab_dir/alttab-relay" "$alttab_key" "$alttab_dir/alttab-relay.cpp"; then
    note "alttab-relay is up to date"
  elif quiet g++ -std=c++20 -O2 -mno-direct-extern-access \
      "$alttab_dir/alttab-relay.cpp" -o "$alttab_dir/alttab-relay" \
      $(pkg-config --cflags --libs Qt6Core Qt6Network); then
    record_build "$alttab_dir/alttab-relay" "$alttab_key"
    note "alttab-relay built"
  else
    warn "alttab-relay didn't build: ALT+Tab takes its slower path"
  fi

  # display-curve: a lifted tone curve for the displays display-fixes.lua lists;
  # a failure only warns.
  curve_dir="dotfiles/hypr/.config/hypr"
  curve_key="$(cc -dumpfullversion) wayland$(pkg-config --modversion wayland-client)"
  curve_gen=$(mktemp -d)
  if ! needs_build "$curve_dir/display-curve" "$curve_key" \
      "$curve_dir/display-curve.c" "$curve_dir/wlr-gamma-control-unstable-v1.xml"; then
    note "display-curve is up to date"
  elif quiet wayland-scanner client-header "$curve_dir/wlr-gamma-control-unstable-v1.xml" \
        "$curve_gen/wlr-gamma-control-unstable-v1-client-protocol.h" \
      && quiet wayland-scanner private-code "$curve_dir/wlr-gamma-control-unstable-v1.xml" "$curve_gen/protocol.c" \
      && quiet cc -O2 -I"$curve_gen" "$curve_dir/display-curve.c" "$curve_gen/protocol.c" \
        -o "$curve_dir/display-curve" -lwayland-client -lm; then
    record_build "$curve_dir/display-curve" "$curve_key"
    note "display-curve built"
  else
    warn "display-curve didn't build: displays in display-fixes.lua keep their own tone curve"
  fi
  rm -rf "$curve_gen"
  return 0
}

# What Settings runs through pkexec.
install_helpers() {
  log "installing the helpers Settings uses"
  # The pkexec helpers live in /usr/local/lib/singularity, off PATH, so they
  # don't turn up in shell completion; remove copies from the old location.
  for old in singularity-remove singularity-vpn singularity-boot singularity-charge \
             singularity-autologin linux-bootmgr-first; do
    [[ -e /usr/local/bin/$old ]] && sudo rm -f "/usr/local/bin/$old"
  done

  # singularity-remove: removes packages the user installed, with their unused
  # dependencies, for Settings > Software Update, through pkexec.
  put /usr/local/lib/singularity/singularity-remove
  put /usr/share/polkit-1/actions/org.singularity.remove.policy

  # singularity-vpn: brings the WireGuard tunnel up or down and sets the kill
  # switch, for the VPN module through pkexec. Keeps only a config's tunnel
  # keys, so nothing in one runs as root.
  put /usr/local/lib/singularity/singularity-vpn
  put /usr/share/polkit-1/actions/org.singularity.vpn.policy

  # singularity-boot: lists systemd-boot's entries and sets the default
  # (LoaderEntryDefault, or Windows' own entry first in the firmware BootOrder)
  # for Settings > Startup, through pkexec with a polkit
  # action for the local session. Root-owned in /usr/local/lib/singularity, off PATH.
  if [[ -n $esp ]]; then
    put /usr/local/lib/singularity/singularity-boot
    put /usr/share/polkit-1/actions/org.singularity.boot.policy
  fi

  # singularity-charge: the firmware's battery charge mode and limits
  # (dell_laptop), for Settings > Power & Idle through pkexec. Takes only a mode
  # and two numbers; root-owned in /usr/local/lib/singularity, off PATH.
  if has charge-modes; then
    put /usr/local/lib/singularity/singularity-charge
    put /usr/share/polkit-1/actions/org.singularity.charge.policy
  fi
  return 0
}
