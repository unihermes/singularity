# Singularity - install.sh: the ly greeter

# Display manager, enabled for next boot (not --now, which would take the
# VT). ly 1.x's unit is a template (ly@tty2), 0.x's plain.
setup_greeter() {
  dm_unit=""
  if have_unit ly@.service; then
    dm_unit="ly@tty2.service"
  elif have_unit ly.service; then
    dm_unit="ly.service"
  fi

  if [[ -n $dm_unit ]]; then
    quiet sudo systemctl enable "$dm_unit"
    # ly owns the VT it runs on, so the getty there has to go or the two fight
    # over tty2 and you get a garbled or flickering greeter.
    if [[ $dm_unit == ly@* ]]; then
      sudo systemctl disable getty@tty2.service &>/dev/null || true
    fi
    # Minimal leaves the default target at multi-user, where ly never starts
    if [[ $(systemctl get-default) != graphical.target ]]; then
      note "switching default boot target to graphical.target"
      quiet sudo systemctl set-default graphical.target
    fi

    # The greeter in Singularity: the VT has no true colour, so its 16-slot
    # palette becomes the ramp (red and green as alert and good) and ly picks
    # slots by index.
    if step_on greeter && [[ -f /etc/ly/config.ini ]]; then
      log "setting up the greeter"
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
  return 0
}
