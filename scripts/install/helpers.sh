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
  local dir=/usr/local/lib/singularity actions=/usr/share/polkit-1/actions/org.singularity
  # They live off PATH, so they don't turn up in shell completion. Each says at
  # its top what it does and takes; its polkit action is for the local session.
  put "$dir"/singularity-{remove,vpn} "$actions".{remove,vpn}.policy
  if [[ -n $esp ]]; then put "$dir/singularity-boot" "$actions.boot.policy"; fi
  if has charge-modes; then put "$dir/singularity-charge" "$actions.charge.policy"; fi
  return 0
}
