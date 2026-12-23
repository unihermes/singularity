#!/usr/bin/env bash
# Hibernation limited to part of the day, from /etc/singularity/hibernate.conf
# (HibernateFrom / HibernateUntil hours; the sleep hook in install.sh does the
# waking and hibernating).
#   hibernate-window.sh active   the file exists: suspends are plain, not suspend-then-hibernate
#   hibernate-window.sh open     the window is open now
set -uo pipefail

conf=/etc/singularity/hibernate.conf
case ${1:-} in
active) [[ -r $conf ]] ;;
open)
  [[ -r $conf ]] || exit 0
  from=19 until=5
  while IFS='=' read -r k v; do
    [[ $v =~ ^[0-9]+$ ]] || continue
    case $k in HibernateFrom) from=$v ;; HibernateUntil) until=$v ;; esac
  done < "$conf"
  h=$((10#$(date +%H)))
  if (( from > until )); then (( h >= from || h < until )); else (( h >= from && h < until )); fi ;;
*) echo "usage: hibernate-window.sh active|open" >&2; exit 2 ;;
esac
