# install.sh's wallpaper series: a folder each in wallpapers/, listed in its
# series.tsv. A series turned off is left out of the checkout with git's sparse
# checkout; in a clone made with --filter=blob:none its images are never downloaded.

# wallpaper_choices -- one choice per series, on unless cleared
wallpaper_choices() {
  local key title size detail
  while IFS=$'\t' read -r key title size detail; do
    choice_add Wallpapers "wallpapers:$key" "$title" "$size MB; $detail"
  done < <(grep -v '^#' wallpapers/series.tsv)
}

# setup_wallpapers -- the checkout as the choices have it
setup_wallpapers() {
  local key
  local -a off=()
  git rev-parse --git-dir &>/dev/null || return 0
  for key in "${choice_keys[@]}"; do
    if [[ $key == wallpapers:* ]] && (( ! choice_state[$key] )); then off+=("!/wallpapers/${key#*:}/"); fi
  done
  if (( ${#off[@]} )); then
    [[ $(git sparse-checkout list 2>/dev/null) != "$(printf '%s\n' '/*' "${off[@]}")" ]] || return 0
    note "wallpapers left out: ${off[*]}"
    quiet git sparse-checkout set --no-cone '/*' "${off[@]}"
  elif [[ $(git config --type=bool core.sparseCheckout) == true ]]; then
    quiet git sparse-checkout disable
  fi
}
