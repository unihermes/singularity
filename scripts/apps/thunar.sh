# Thunar: shorter names for the places in its sidebar (English only), and names too
# long for the list view cut in the middle, with a checkbox before
# each; selected icons keep their colours, and open windows follow the look.
applies() { command -v thunar >/dev/null && command -v msgfmt >/dev/null; }
apply() {
  local built name plugin
  sudo msgfmt -o /usr/share/locale/en_US/LC_MESSAGES/thunar.mo \
    system/usr/share/locale/en_US/LC_MESSAGES/thunar.po
  built=$(mktemp)
  for name in thunar-middle-ellipsis thunar-live-css thunar-checkboxes thunar-plain-icons; do
    plugin=/usr/lib/thunarx-3/$name.so
    # shellcheck disable=SC2046  # a list of flags
    cc -shared -fPIC -O2 -o "$built" "scripts/apps/$name.c" \
      $(pkg-config --cflags --libs thunarx-3 gtk+-3.0)
    cmp -s "$built" "$plugin" || sudo install -m 755 "$built" "$plugin"
  done
  rm -f "$built"
}
