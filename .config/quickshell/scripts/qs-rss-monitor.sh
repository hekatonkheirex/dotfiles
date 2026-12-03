#!/usr/bin/env bash
# Samples quickshell memory every 120s -> ~/.cache/qs-rss/progress.log (survives reboot).
log=${HOME:?}/.cache/qs-rss/progress.log
mkdir -p "${HOME:?}/.cache/qs-rss"
while true; do
  pid=$(systemctl --user show quickshell.service -p MainPID --value 2>/dev/null || true)
  if [ "${pid:-0}" -gt 0 ] 2>/dev/null; then
    cg=""
    control_group=$(systemctl --user show quickshell.service -p ControlGroup --value 2>/dev/null || true)
    if [ -n "$control_group" ]; then
      cg="/sys/fs/cgroup$control_group"
    else
      control_group=$(awk -F: '$1 == "0" { print $3; exit }' "/proc/$pid/cgroup" 2>/dev/null || true)
      [ -n "$control_group" ] && cg="/sys/fs/cgroup$control_group"
    fi
    rss=$(awk '/VmRSS/{print int($2/1024)}' "/proc/$pid/status")
    anon=$(awk '/^Anonymous/{print int($2/1024)}' "/proc/$pid/smaps_rollup")
    shm=$(awk '/^Shared_(Clean|Dirty)/{s+=$2} END{print int(s/1024)}' "/proc/$pid/smaps_rollup")
    thr=$(awk '/Threads/{print $2}' "/proc/$pid/status")
    fds=$(ls "/proc/$pid/fd" 2>/dev/null | wc -l)
    if [ -n "$cg" ] && [ -r "$cg/memory.current" ]; then
      cur=$(awk '{print int($1/1048576)}' "$cg/memory.current")
    else
      cur=0
    fi
    up=$(ps -o etimes= -p "$pid" | tr -d ' ')
    echo "$(date -Is) qs-rss rss=${rss}MB anon=${anon}MB shared=${shm}MB cgroup=${cur}MB threads=$thr fds=$fds up=${up}s pid=$pid" >> "$log"
  else echo "$(date -Is) qs-rss not running" >> "$log"; fi
  sleep 120
done
