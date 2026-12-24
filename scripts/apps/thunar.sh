# Thunar: shorter names for the places in its sidebar (English only), and names too
# long for the list view cut in the middle, which Thunar does itself from 4.21.4.
applies() { command -v thunar >/dev/null && command -v msgfmt >/dev/null; }
apply() {
  local built plugin=/usr/lib/thunarx-3/thunar-middle-ellipsis.so
  sudo msgfmt -o /usr/share/locale/en_US/LC_MESSAGES/thunar.mo \
    system/usr/share/locale/en_US/LC_MESSAGES/thunar.po
  if (( $(vercmp "$(pkg-config --modversion thunarx-3)" 4.21.4) >= 0 )); then
    sudo rm -f "$plugin"
    return
  fi
  built=$(mktemp)
  # shellcheck disable=SC2046  # a list of flags
  cc -shared -fPIC -O2 -o "$built" scripts/apps/thunar-middle-ellipsis.c \
    $(pkg-config --cflags --libs thunarx-3 gtk+-3.0)
  cmp -s "$built" "$plugin" || sudo install -m 755 "$built" "$plugin"
  rm -f "$built"
}
