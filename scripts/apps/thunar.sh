# Thunar: shorter names for the places in its sidebar (English only).
applies() { command -v thunar >/dev/null && command -v msgfmt >/dev/null; }
apply() {
  sudo msgfmt -o /usr/share/locale/en_US/LC_MESSAGES/thunar.mo \
    system/usr/share/locale/en_US/LC_MESSAGES/thunar.po
}
