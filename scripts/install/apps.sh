# Singularity - install.sh: default apps, and the fixes in scripts/apps

# Font and icon caches, and the user's folders.
refresh_caches() {
  log "refreshing fonts and icons"
  fc-cache -f
  gtk-update-icon-cache -f /usr/share/icons/kora 2>/dev/null || true
  xdg-user-dirs-update || true
  return 0
}

# first_app DESKTOP... -- the first of these .desktop files that is installed
first_app() {
  local desktop
  for desktop in "$@"; do
    if [[ -f /usr/share/applications/$desktop || -f $HOME/.local/share/applications/$desktop ]]; then
      echo "$desktop"
      return 0
    fi
  done
  return 1
}

# opens "DESKTOP..." TYPE... -- gives the types to the first of the apps that
# is installed; with none, they stay with whatever claims them.
opens() {
  local desktop type apps=$1; shift
  # shellcheck disable=SC2086  # a list of names
  desktop=$(first_app $apps) || { note "none of $apps is installed, leaving $*"; return 0; }
  for type in "$@"; do quiet xdg-mime default "$desktop" "$type" || true; done
}

# Which app opens what.
set_default_apps() {
  local browser
  log "setting the default apps"
  opens thunar.desktop inode/directory
  opens org.pwmt.zathura.desktop application/pdf
  quiet xdg-settings set default-url-scheme-handler file thunar.desktop || true

  # Named outright: zathura's plugin claims images too.
  opens imv.desktop image/png image/jpeg image/gif image/webp image/bmp \
    image/tiff image/svg+xml
  opens mpv.desktop video/mp4 video/x-matroska video/webm video/quicktime \
    video/x-msvideo audio/mpeg audio/flac audio/ogg audio/x-wav audio/mp4

  # structured text inherits from text/plain only, so it's named outright
  opens "codium.desktop code.desktop cursor.desktop dev.zed.Zed.desktop" \
    application/json application/xml application/x-yaml

  # Browser and mail only when nothing has claimed them yet, so a later choice
  # survives reruns.
  unclaimed() { [[ -z $(xdg-mime query default "$1" 2>/dev/null) ]]; }
  if unclaimed x-scheme-handler/https; then
    browser=$(first_app floorp.desktop zen.desktop firefox.desktop librewolf.desktop helium.desktop \
      brave-browser.desktop chromium.desktop google-chrome.desktop vivaldi-stable.desktop) || browser=
    if [[ -n $browser ]]; then
      opens "$browser" x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml
      quiet xdg-settings set default-web-browser "$browser" || true
    fi
  fi
  if unclaimed x-scheme-handler/mailto; then
    opens org.mozilla.Thunderbird.desktop x-scheme-handler/mailto message/rfc822
  fi
  return 0
}

# The fixes in scripts/apps, for the apps that are installed. Each file has
# applies() (is there anything to fix here?) and apply().
fix_apps() {
  local f name rc
  log "fitting the installed apps to the desktop"
  for f in scripts/apps/*.sh; do
    name=${f##*/}; name=${name%.sh}
    rc=0
    # its own bash, so a failing command ends the fix and not the install
    quiet bash -euo pipefail -c \
      'source ./scripts/lib.sh; source "$1"; if applies; then apply; fi' _ "$f" || rc=$?
    if (( rc )); then
      warn "$name: couldn't be set up"
    else
      note "$name: done, or not installed"
    fi
  done
  return 0
}

# The sidebar's Antigravity tab. The AUR's by name: CachyOS's repository has
# one too, whose server answers with a web page when its list is out of date.
install_antigravity() {
  if ! $setup_only && step_on antigravity && ! command -v agy &>/dev/null; then
    log "installing the Antigravity CLI"
    quiet yay -S --needed --noconfirm --answerclean None --answerdiff None aur/antigravity-cli \
      || warn "could not install the Antigravity CLI (yay -S aur/antigravity-cli)"
  fi
  return 0
}

# The sidebar's Codex tab.
install_codex() {
  # npm's package is the maintained one
  # (the AUR has only forks and stale -git builds).
  if ! $setup_only && step_on codex && ! command -v codex &>/dev/null; then
    log "installing the Codex CLI"
    quiet sudo npm install -g @openai/codex || warn "could not install the Codex CLI (sudo npm install -g @openai/codex)"
  fi
  return 0
}
