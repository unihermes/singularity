# Floorp: a new window opens at full size rather than small in the corner. It
# saves its windows' real size, not the maximized state Hyprland reports.
# Its package owns neither file, so updates keep them.
applies() { [[ -d /usr/lib/floorp ]]; }
apply() {
  put /usr/lib/floorp/defaults/pref/autoconfig.js
  put /usr/lib/floorp/floorp.cfg
}
