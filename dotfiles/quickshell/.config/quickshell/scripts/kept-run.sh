#!/bin/sh
# Runs a command apart from the shell, for services/KeptProcess.qml: this script
# goes down with the shell, the command doesn't, and the next shell waits on it.
#   kept-run.sh DIR INFO COMMAND...   start it, then wait for it to end
#   kept-run.sh DIR                   wait for the one already running, if any
# Prints "running INFO" for one it found, "ended CODE INFO" and the last of its
# errors once it's over (-1: killed before it could say), and always "done" last.
# DIR: lock (held while it runs), info, pid, out, err, rc (its exit code, until told).
dir=${1:?}

if [ $# -gt 1 ]; then
  info=$2; shift 2
  mkdir -p "$dir"
  if ! flock -n "$dir/lock" true; then echo done; exit 1; fi
  rm -f "$dir/rc" "$dir/pid"
  printf '%s\n' "$info" > "$dir/info"
  # -o: what the command leaves running doesn't hold the lock
  setsid -f -w flock -n -o "$dir/lock" sh -c '
    sh -c '\''echo $$ > "$0/pid"; exec "$@"'\'' "$0" "$@" > "$0/out" 2> "$0/err"
    echo $? > "$0/rc"' "$dir" "$@" </dev/null >/dev/null 2>&1
  held=1
else
  held=
  if [ -e "$dir/info" ] && ! flock -n "$dir/lock" true; then
    held=1
    printf 'running %s\n' "$(cat "$dir/info")"
    flock "$dir/lock" true
  fi
fi

# one that ended while no shell was up is told of too; one a crash took isn't
if [ -n "$held" ] || [ -e "$dir/rc" ]; then
  printf 'ended %s %s\n' "$(cat "$dir/rc" 2>/dev/null || echo -1)" "$(cat "$dir/info" 2>/dev/null)"
  tail -n 20 "$dir/err" 2>/dev/null
  # the last error may have no newline
  echo
fi
rm -f "$dir/rc" "$dir/pid" "$dir/info"
echo done
