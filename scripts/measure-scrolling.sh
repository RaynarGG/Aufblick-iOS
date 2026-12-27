#!/usr/bin/env bash
# Watches the app in the simulator while ScrollingTests rests and scrolls: processor time per phase, and what
# the main thread was busy with. Usage: scripts/measure-scrolling.sh OUTPUT_FOLDER, ends once OUTPUT_FOLDER/done exists.
set -uo pipefail
out=$1
last=""
while [ ! -f "$out/done" ]; do
  phase=$(cat /tmp/aufblick-phase 2>/dev/null || true)
  pid=$(pgrep -x Aufblick | tail -n 1)
  if [ -n "$pid" ] && [ "$phase" != "$last" ]; then
    last=$phase
    echo "$(date +%s) $phase $(ps -o cputime= -p "$pid" | tr -d ' ') $pid" >> "$out/cpu.txt"
    case $phase in
      *.idle | *.scroll | *.wait) sample "$pid" 5 2 -file "$out/$phase.sample.txt" > /dev/null 2>&1 & ;;
    esac
  fi
  sleep 0.1
done
wait
