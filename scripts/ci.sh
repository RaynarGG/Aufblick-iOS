#!/usr/bin/env bash
# Waits for the CI run of the newest pushed commit that isn't marked [skip ci], and prints its
# result and errors. Push a [skip ci] commit on its own, or its parents won't be built either.
# Usage: scripts/ci.sh            wait (up to 9 minutes; exit code 2 means "still running, call again")
#        scripts/ci.sh shots DIR  download that run's screenshots into DIR
#        WORKFLOW=TestFlight scripts/ci.sh   the same for the upload to TestFlight
set -euo pipefail
cd "$(dirname "$0")/.."
repo=repos/raynargg/aufblick-ios
workflow=${WORKFLOW:-iOS CI}
for sha in $(git rev-list -n 20 HEAD); do
  git log -1 --format=%B "$sha" | grep -qF '[skip ci]' || break
done
if ! git merge-base --is-ancestor "$sha" '@{upstream}'; then
  echo "Commit ${sha:0:7} isn't pushed, so there is no build to wait for."
  exit 1
fi
run() { gh api "$repo/actions/runs?head_sha=$sha" --jq "[.workflow_runs[] | select(.name == \"$workflow\")][0].$1 // empty"; }

if [ "${1:-}" = shots ]; then
  mkdir -p "$2"
  # One for each Mac that ran a part of the tests.
  ids=$(gh api "$repo/actions/runs/$(run id)/artifacts" --jq '.artifacts[] | select(.name | startswith("screenshots")) | .id')
  [ -n "$ids" ] || { echo "This build has no screenshots."; exit 1; }
  for id in $ids; do
    { gh api "$repo/actions/artifacts/$id/zip" > "$2/$id.zip"
      python3 -I -m zipfile -e "$2/$id.zip" "$2" && rm "$2/$id.zip"; } &
  done
  wait
  [ -z "$(find "$2" -name '*.zip')" ] || { echo "A download failed, try again."; exit 1; }
  ls "$2"
  exit
fi

deadline=$((SECONDS + 540))
until [ "$(run status)" = completed ]; do
  [ $SECONDS -lt $deadline ] || { echo "still running: $(run html_url)"; exit 2; }
  sleep 15
done

echo "$(run conclusion): $(run html_url)"
[ "$(run conclusion)" = success ] && exit 0
gh api "$repo/actions/runs/$(run id)/jobs" --jq '.jobs[] | select(.conclusion | IN("success", "skipped") | not) | .id' | while read -r job; do
  gh api "$repo/actions/jobs/$job" --jq '"FAILED: \(.name) at \([.steps[]? | select(.conclusion == "failure") | .name] | join(", "))"'
  notes=$(gh api "$repo/check-runs/$job/annotations" --jq '.[] | "\(.path):\(.start_line): \(.message)"')
  echo "$notes"
  if grep -q 'not acquired by Runner' <<< "$notes"; then
    echo "No Mac was free, the code is not to blame. Start it again: gh api -X POST $repo/actions/runs/$(run id)/rerun-failed-jobs"
    continue
  fi
  # Failed tests only show up in the log. The timestamps in front of each line are cut off.
  gh api "$repo/actions/jobs/$job/logs" | cut -c30- | grep -E "error: -\[|(^|: )error: |' failed|✘" | sort -u | head -30 || true
done
exit 1
