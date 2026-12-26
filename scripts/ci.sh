#!/usr/bin/env bash
# Waits for the CI run of the current commit and prints its result and errors.
# Usage: scripts/ci.sh            wait (up to 9 minutes; exit code 2 means "still running, call again")
#        scripts/ci.sh shots DIR  download that run's screenshots into DIR
set -euo pipefail
cd "$(dirname "$0")/.."
repo=repos/raynargg/aufblick-ios
sha=$(git rev-parse HEAD)
run() { gh api "$repo/actions/runs?head_sha=$sha" --jq ".workflow_runs[0].$1 // empty"; }

if [ "${1:-}" = shots ]; then
  id=$(gh api "$repo/actions/runs/$(run id)/artifacts" --jq '.artifacts[] | select(.name == "screenshots") | .id')
  mkdir -p "$2"
  gh api "$repo/actions/artifacts/$id/zip" > "$2/screenshots.zip"
  python3 -I -m zipfile -e "$2/screenshots.zip" "$2" && rm "$2/screenshots.zip" && ls "$2"
  exit
fi

deadline=$((SECONDS + 540))
until [ "$(run status)" = completed ]; do
  [ $SECONDS -lt $deadline ] || { echo "still running: $(run html_url)"; exit 2; }
  sleep 15
done

echo "$(run conclusion): $(run html_url)"
[ "$(run conclusion)" = success ] && exit 0
gh api "$repo/actions/runs/$(run id)/jobs" --jq '.jobs[] | select(.conclusion == "failure") | .id' | while read -r job; do
  gh api "$repo/actions/jobs/$job" --jq '"FAILED: \(.name) at \([.steps[] | select(.conclusion == "failure") | .name] | join(", "))"'
  gh api "$repo/check-runs/$job/annotations" --jq '.[] | "\(.path):\(.start_line): \(.message)"'
done
exit 1
